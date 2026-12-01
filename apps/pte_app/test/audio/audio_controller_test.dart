// FT2-A: audio controller and service behaviour (Review 2 §A, §F).
import 'dart:async';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pte_app/audio/audio_cache.dart';
import 'package:pte_app/audio/audio_controller.dart';
import 'package:pte_app/audio/audio_service.dart';
import 'package:pte_app/audio/audio_types.dart';

import 'fakes.dart';

void main() {
  late List<FakeBackend> backends;
  late FakeResolver resolver;
  late StreamController<AudioSystemEvent> system;
  late AudioService service;
  var focusGranted = true;

  setUp(() {
    backends = [];
    resolver = FakeResolver();
    system = StreamController<AudioSystemEvent>.broadcast(sync: true);
    focusGranted = true;
    service = AudioService(
      backendFactory: () {
        final b = FakeBackend();
        backends.add(b);
        return b;
      },
      resolver: resolver,
      systemEvents: system.stream,
      activate: () async => focusGranted,
      observeLifecycle: false,
    );
  });

  AudioController practice() => service.controller(asset, AudioPolicy.practice);
  AudioController exam([int pre = 3]) => service.controller(
    asset,
    AudioPolicy.exam(preDelay: Duration(seconds: pre)),
  );

  group('loading', () {
    test('loading -> ready with duration', () async {
      final c = practice();
      final seen = <AudioStatus>[];
      c.addListener(() => seen.add(c.state.status));
      await c.load();
      expect(seen, [AudioStatus.loading, AudioStatus.ready]);
      expect(c.state.duration, const Duration(seconds: 40));
    });

    test(
      'load failure -> error with a clear message, then retry works',
      () async {
        final c = practice();
        resolver.error = AudioUnavailable('No connection.');
        await c.load();
        expect(c.state.status, AudioStatus.error);
        expect(c.state.error, 'No connection.');
        resolver.error = null;
        await c.retry();
        expect(c.state.status, AudioStatus.ready);
      },
    );

    test('player failure (undecodable file) -> error', () async {
      final c = practice();
      // the backend for c is created eagerly
      backends.last.loadError = Exception('decoder');
      await c.load();
      expect(c.state.status, AudioStatus.error);
      expect(c.state.error, 'The audio could not be loaded.');
    });

    test(
      'slow network: stays loading; concurrent loads share one request',
      () async {
        final c = practice();
        resolver.gate = Completer<void>();
        final a = c.load();
        final b = c.load();
        await Future<void>.delayed(Duration.zero);
        expect(c.state.status, AudioStatus.loading);
        resolver.gate!.complete();
        await Future.wait([a, b]);
        expect(resolver.resolves, 1);
        expect(c.state.status, AudioStatus.ready);
      },
    );

    test('disposed while loading: no state change, player released', () async {
      final c = practice();
      resolver.gate = Completer<void>();
      final f = c.load();
      await c.dispose();
      resolver.gate!.complete();
      await f;
      expect(backends.last.disposed, isTrue);
      expect(backends.last.calls, isNot(contains('play')));
    });
  });

  group('practice playback', () {
    test(
      'play, duplicate play ignored, pause, resume, replay, speed',
      () async {
        final c = practice();
        await c.load();
        await Future.wait([c.play(), c.play(), c.play()]);
        final b = backends.last;
        expect(b.count('play'), 1);
        expect(c.state.status, AudioStatus.playing);
        await c.pause();
        expect(c.state.status, AudioStatus.paused);
        await c.play();
        expect(c.state.playsStarted, 1); // resume is not a new play
        b.finish();
        await Future<void>.delayed(Duration.zero);
        expect(c.state.status, AudioStatus.completed);
        await c.play(); // replay after completion
        expect(c.state.playsStarted, 2);
        expect(b.calls, contains('seek:0'));
        await c.setSpeed(0.75);
        expect(c.state.speed, 0.75);
        await c.setSpeed(3.0); // not offered
        expect(c.state.speed, 0.75);
      },
    );

    test('only one prompt plays at a time', () async {
      final a = practice();
      final b = practice();
      await a.load();
      await b.load();
      await a.play();
      await b.play();
      expect(a.state.status, AudioStatus.paused);
      expect(b.state.status, AudioStatus.playing);
      expect(service.active, same(b));
    });

    test(
      'interruption pauses; interruption end does not auto-resume',
      () async {
        final c = practice();
        await c.load();
        await c.play();
        system.add(AudioSystemEvent.interruptionBegan);
        expect(c.state.status, AudioStatus.paused);
        system.add(AudioSystemEvent.interruptionEnded);
        expect(c.state.status, AudioStatus.paused);
        expect(backends.last.count('play'), 1);
      },
    );

    test('headphones unplugged (becoming noisy) pauses', () async {
      final c = practice();
      await c.load();
      await c.play();
      system.add(AudioSystemEvent.becomingNoisy);
      expect(c.state.status, AudioStatus.paused);
    });

    test(
      'audio focus refused (call in progress) -> paused, not playing',
      () async {
        final c = practice();
        await c.load();
        focusGranted = false;
        await c.play();
        expect(c.state.status, AudioStatus.paused);
        expect(backends.last.count('play'), 0);
      },
    );

    test('dispose during playback stops the player; no later events', () async {
      final c = practice();
      await c.load();
      await c.play();
      final b = backends.last;
      await c.dispose();
      expect(b.calls, containsAllInOrder(['stop', 'dispose']));
      b.finish(); // must not throw or notify after dispose
      await Future<void>.delayed(Duration.zero);
      expect(service.active, isNull);
    });
  });

  group('exam playback', () {
    test('countdown then autoplay exactly once; no user controls', () {
      fakeAsync((fa) {
        final c = exam(3);
        c.load();
        fa.flushMicrotasks();
        expect(c.state.status, AudioStatus.countdown);
        expect(c.state.countdown, const Duration(seconds: 3));
        fa.elapse(const Duration(seconds: 2));
        expect(c.state.countdown, const Duration(seconds: 1));
        expect(backends.last.count('play'), 0);
        fa.elapse(const Duration(seconds: 1));
        fa.flushMicrotasks();
        expect(c.state.status, AudioStatus.playing);
        // No controls in the exam.
        c.pause();
        c.seek(Duration.zero);
        c.setSpeed(1.25);
        c.replay();
        c.play();
        fa.flushMicrotasks();
        expect(c.state.status, AudioStatus.playing);
        expect(c.state.speed, 1.0);
        backends.last.finish();
        fa.flushMicrotasks();
        expect(c.state.status, AudioStatus.completed);
        c.play();
        c.replay();
        fa.flushMicrotasks();
        expect(backends.last.count('play'), 1); // played once only
        expect(c.state.playsStarted, 1);
      });
    });

    test('interruption: paused, counted, continues from same position on '
        'resume (never restarts), never auto-resumes', () {
      fakeAsync((fa) {
        final c = exam(0);
        c.load();
        fa.flushMicrotasks();
        expect(c.state.status, AudioStatus.playing);
        backends.last.positionsCtl.add(const Duration(seconds: 12));
        fa.flushMicrotasks();
        system.add(AudioSystemEvent.interruptionBegan);
        expect(c.state.status, AudioStatus.paused);
        expect(c.state.awaitingResume, isTrue);
        expect(c.state.interrupted, isTrue);
        system.add(AudioSystemEvent.interruptionEnded);
        fa.flushMicrotasks();
        expect(c.state.status, AudioStatus.paused); // no automatic replay
        c.resume();
        fa.flushMicrotasks();
        expect(c.state.status, AudioStatus.playing);
        expect(c.state.playsStarted, 1);
        expect(backends.last.calls, isNot(contains('seek:0')));
      });
    });

    test('backgrounding during the exam countdown is an interruption; the '
        'remaining countdown continues on resume', () {
      fakeAsync((fa) {
        final c = exam(7);
        c.load();
        fa.flushMicrotasks();
        fa.elapse(const Duration(seconds: 3));
        system.add(AudioSystemEvent.backgrounded);
        expect(c.state.interruptions, 1);
        fa.elapse(const Duration(seconds: 30));
        expect(backends.last.count('play'), 0); // not played while away
        c.resume();
        fa.elapse(const Duration(seconds: 4));
        fa.flushMicrotasks();
        expect(c.state.status, AudioStatus.playing);
      });
    });

    test('playback error mid-prompt: flagged; retry continues from the '
        'stopped position', () {
      fakeAsync((fa) {
        final c = exam(0);
        c.load();
        fa.flushMicrotasks();
        backends.last.positionsCtl.add(const Duration(seconds: 20));
        fa.flushMicrotasks();
        backends.last.errorsCtl.add(Exception('network'));
        fa.flushMicrotasks();
        expect(c.state.status, AudioStatus.error);
        expect(c.state.interrupted, isTrue);
        c.retry();
        fa.flushMicrotasks();
        expect(backends.last.calls, contains('seek:20'));
        expect(c.state.awaitingResume, isTrue);
        c.resume();
        fa.flushMicrotasks();
        expect(c.state.status, AudioStatus.playing);
        expect(c.state.playsStarted, 1);
      });
    });

    test('question time expires during playback: dispose stops audio', () {
      fakeAsync((fa) {
        final c = exam(0);
        c.load();
        fa.flushMicrotasks();
        expect(backends.last.playing, isTrue);
        c.dispose();
        fa.flushMicrotasks();
        expect(backends.last.playing, isFalse); // stopped immediately
        expect(service.active, isNull);
        // Player disposal is covered by the practice dispose test (it awaits
        // root-zone futures that fakeAsync does not drive).
      });
    });
  });

  group('cache and offline', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('audio_cache'));
    tearDown(() => tmp.deleteSync(recursive: true));

    const remote = AudioSourceRef(uri: 'https://cdn.example.test/a/b.mp3');

    test('downloads once, then plays offline from the cache', () async {
      var requests = 0;
      var online = true;
      final r = CachingAudioResolver(
        directory: () async => tmp,
        retryDelay: Duration.zero,
        client: MockClient((req) async {
          requests++;
          if (!online) throw const SocketException('offline');
          return http.Response.bytes(List.filled(1000, 7), 200);
        }),
      );
      expect(await r.availableOffline(remote), isFalse);
      final a = await r.resolve(remote);
      expect(a.kind, ResolvedKind.file);
      online = false;
      final b = await r.resolve(remote);
      expect(b.path, a.path);
      expect(requests, 1);
      expect(await r.availableOffline(remote), isTrue);
    });

    test('offline and not cached: clear error after retries', () async {
      var requests = 0;
      final r = CachingAudioResolver(
        directory: () async => tmp,
        retryDelay: Duration.zero,
        client: MockClient((_) async {
          requests++;
          throw const SocketException('offline');
        }),
      );
      await expectLater(
        r.resolve(remote),
        throwsA(
          isA<AudioUnavailable>().having(
            (e) => e.message,
            'message',
            contains('not available offline'),
          ),
        ),
      );
      expect(requests, 3);
    });

    test(
      'transient failure recovers on retry; no partial file is kept',
      () async {
        var n = 0;
        final r = CachingAudioResolver(
          directory: () async => tmp,
          retryDelay: Duration.zero,
          client: MockClient((_) async {
            n++;
            if (n == 1) return http.Response('', 503);
            return http.Response.bytes(List.filled(10, 1), 200);
          }),
        );
        final f = await r.resolve(remote);
        expect(File(f.path).lengthSync(), 10);
        final leftovers = tmp
            .listSync(recursive: true)
            .where((e) => e.path.endsWith('.part'));
        expect(leftovers, isEmpty);
      },
    );

    test('duplicate concurrent requests share one download', () async {
      var requests = 0;
      final r = CachingAudioResolver(
        directory: () async => tmp,
        client: MockClient((_) async {
          requests++;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return http.Response.bytes(List.filled(10, 1), 200);
        }),
      );
      await Future.wait([
        r.resolve(remote),
        r.resolve(remote),
        r.preload(remote),
      ]);
      expect(requests, 1);
    });

    test('bundled assets are always available offline', () async {
      final r = CachingAudioResolver(directory: () async => tmp);
      expect(await r.availableOffline(asset), isTrue);
      expect((await r.resolve(asset)).kind, ResolvedKind.asset);
    });

    test('cache is pruned to its size limit (oldest first)', () async {
      final r = CachingAudioResolver(
        directory: () async => tmp,
        maxCacheBytes: 25,
        client: MockClient(
          (_) async => http.Response.bytes(List.filled(10, 1), 200),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await r.resolve(AudioSourceRef(uri: 'https://x.test/$i.mp3'));
        await Future<void>.delayed(const Duration(milliseconds: 30));
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final files = Directory('${tmp.path}/audio_cache').listSync();
      expect(files.length, lessThanOrEqualTo(3));
    });
  });
}
