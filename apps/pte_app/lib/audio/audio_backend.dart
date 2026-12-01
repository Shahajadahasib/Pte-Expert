import 'dart:async';

import 'package:just_audio/just_audio.dart';

import 'audio_types.dart';

/// The thin seam over the platform player. The app uses [JustAudioBackend];
/// tests use a fake. Everything with logic lives in AudioController.
abstract class AudioBackend {
  /// Opens the source; returns its duration if known. Throws on failure.
  Future<Duration?> load(ResolvedAudio source);

  /// Starts playback (returns once started, not when finished).
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setSpeed(double speed);
  Future<void> stop();
  Stream<Duration> get positions;

  /// Emits once each time playback reaches the end.
  Stream<void> get completions;

  /// Asynchronous playback errors (decoding, network, device).
  Stream<Object> get errors;
  Future<void> dispose();
}

/// just_audio 0.10.x (D-10). Remote audio is downloaded to the cache first,
/// so the player normally opens local files only; `url` is used on the web.
class JustAudioBackend implements AudioBackend {
  JustAudioBackend() {
    _sub = _player.playerStateStream.listen((s) {
      if (s.processingState == ProcessingState.completed) {
        _completions.add(null);
      }
    }, onError: _errors.add);
    _eventSub = _player.playbackEventStream.listen(
      (_) {},
      onError: (Object e, StackTrace _) => _errors.add(e),
    );
  }

  final _player = AudioPlayer();
  final _completions = StreamController<void>.broadcast();
  final _errors = StreamController<Object>.broadcast();
  late final StreamSubscription<PlayerState> _sub;
  late final StreamSubscription<PlaybackEvent> _eventSub;

  @override
  Future<Duration?> load(ResolvedAudio source) => switch (source.kind) {
    ResolvedKind.asset => _player.setAsset(source.path),
    ResolvedKind.file => _player.setFilePath(source.path),
    ResolvedKind.url => _player.setUrl(source.path),
  };

  @override
  Future<void> play() async {
    // just_audio's play() completes only when playback stops; don't await.
    unawaited(_player.play().catchError((Object e) => _errors.add(e)));
  }

  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> seek(Duration position) => _player.seek(position);
  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);
  @override
  Future<void> stop() => _player.stop();
  @override
  Stream<Duration> get positions => _player.positionStream;
  @override
  Stream<void> get completions => _completions.stream;
  @override
  Stream<Object> get errors => _errors.stream;

  @override
  Future<void> dispose() async {
    await _sub.cancel();
    await _eventSub.cancel();
    await _player.dispose();
    await _completions.close();
    await _errors.close();
  }
}
