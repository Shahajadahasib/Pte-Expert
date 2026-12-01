import 'dart:async';

import 'package:pte_app/audio/audio_backend.dart';
import 'package:pte_app/audio/audio_cache.dart';
import 'package:pte_app/audio/audio_types.dart';

/// Controllable player for audio tests.
class FakeBackend implements AudioBackend {
  final positionsCtl = StreamController<Duration>.broadcast();
  final completionsCtl = StreamController<void>.broadcast();
  final errorsCtl = StreamController<Object>.broadcast();
  final calls = <String>[];
  Object? loadError;
  Duration duration = const Duration(seconds: 40);
  Completer<void>? loadGate;
  bool playing = false;
  bool disposed = false;
  ResolvedAudio? loaded;

  @override
  Future<Duration?> load(ResolvedAudio source) async {
    calls.add('load');
    if (loadGate != null) await loadGate!.future;
    if (loadError != null) throw loadError!;
    loaded = source;
    return duration;
  }

  @override
  Future<void> play() async {
    calls.add('play');
    playing = true;
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    playing = false;
  }

  @override
  Future<void> seek(Duration position) async =>
      calls.add('seek:${position.inSeconds}');
  @override
  Future<void> setSpeed(double speed) async => calls.add('speed:$speed');
  @override
  Future<void> stop() async {
    calls.add('stop');
    playing = false;
  }

  void finish() {
    playing = false;
    completionsCtl.add(null);
  }

  @override
  Stream<Duration> get positions => positionsCtl.stream;
  @override
  Stream<void> get completions => completionsCtl.stream;
  @override
  Stream<Object> get errors => errorsCtl.stream;
  @override
  Future<void> dispose() async {
    calls.add('dispose');
    disposed = true;
  }

  int count(String c) => calls.where((x) => x == c).length;
}

class FakeResolver implements AudioResolver {
  Object? error;
  Completer<void>? gate;
  int resolves = 0;
  @override
  Future<ResolvedAudio> resolve(AudioSourceRef s) async {
    resolves++;
    if (gate != null) await gate!.future;
    if (error != null) throw error!;
    return s.isAsset
        ? ResolvedAudio.asset(s.assetPath)
        : ResolvedAudio.file('/c/x');
  }

  @override
  Future<void> preload(AudioSourceRef s) async {}
  @override
  Future<bool> availableOffline(AudioSourceRef s) async => s.isAsset;
}

const asset = AudioSourceRef(uri: 'asset:assets/audio/x.mp3');
