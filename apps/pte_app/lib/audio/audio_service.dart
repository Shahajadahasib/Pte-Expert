import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import 'audio_backend.dart';
import 'audio_cache.dart';
import 'audio_controller.dart';
import 'audio_session_events.dart';
import 'audio_types.dart';

/// App-wide audio coordinator (FT2-A).
///
/// - creates one [AudioController] per prompt;
/// - guarantees a single active playback (starting one pauses any other);
/// - forwards interruptions, headphone/Bluetooth disconnects and app
///   backgrounding to the active controller.
class AudioService with WidgetsBindingObserver {
  AudioService({
    required AudioBackend Function() backendFactory,
    required this.resolver,
    Stream<AudioSystemEvent>? systemEvents,
    Future<bool> Function()? activate,
    bool observeLifecycle = true,
  }) : _backendFactory = backendFactory,
       _activate = activate ?? (() async => true) {
    _eventSub = systemEvents?.listen(_dispatch);
    if (observeLifecycle) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
  }

  /// Production wiring: just_audio + audio_session + file cache.
  static Future<AudioService> platform() async {
    AudioSessionEvents? session;
    try {
      session = await AudioSessionEvents.create();
    } on Object {
      // Platforms without an audio session (tests, some desktops).
    }
    return AudioService(
      backendFactory: JustAudioBackend.new,
      resolver: CachingAudioResolver(
        directory: getApplicationSupportDirectory,
        streamWithoutCache: kIsWeb,
      ),
      systemEvents: session?.events,
      activate: session?.activate,
    );
  }

  /// For builds/tests without audio: every load fails with a clear message.
  factory AudioService.unavailable() => AudioService(
    backendFactory: _UnavailableBackend.new,
    resolver: _UnavailableResolver(),
    observeLifecycle: false,
  );

  final AudioBackend Function() _backendFactory;
  final AudioResolver resolver;
  final Future<bool> Function() _activate;
  StreamSubscription<AudioSystemEvent>? _eventSub;
  bool _observing = false;
  AudioController? _active;

  AudioController? get active => _active;

  AudioController controller(AudioSourceRef source, AudioPolicy policy) =>
      AudioController(
        source: source,
        policy: policy,
        backend: _backendFactory(),
        resolver: resolver,
        acquire: _acquireFor,
        release: (c) {
          if (identical(_active, c)) _active = null;
        },
        claim: (c) {
          final previous = _active;
          if (previous != null && !identical(previous, c)) {
            previous.yieldTo(c);
          }
          _active = c;
        },
      );

  Future<bool> _acquireFor(AudioController c) async {
    final previous = _active;
    if (previous != null && !identical(previous, c)) {
      await previous.yieldTo(c);
    }
    if (!await _activate()) return false;
    _active = c;
    return true;
  }

  void _dispatch(AudioSystemEvent e) => _active?.onSystemEvent(e);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _dispatch(AudioSystemEvent.backgrounded);
    }
  }

  Future<void> dispose() async {
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    await _eventSub?.cancel();
  }
}

class _UnavailableResolver implements AudioResolver {
  @override
  Future<ResolvedAudio> resolve(AudioSourceRef source) async =>
      throw AudioUnavailable('Audio is not available in this build.');
  @override
  Future<void> preload(AudioSourceRef source) async {}
  @override
  Future<bool> availableOffline(AudioSourceRef source) async => false;
}

class _UnavailableBackend implements AudioBackend {
  @override
  Future<Duration?> load(ResolvedAudio source) async =>
      throw AudioUnavailable('Audio is not available in this build.');
  @override
  Future<void> play() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> setSpeed(double speed) async {}
  @override
  Future<void> stop() async {}
  @override
  Stream<Duration> get positions => const Stream.empty();
  @override
  Stream<void> get completions => const Stream.empty();
  @override
  Stream<Object> get errors => const Stream.empty();
  @override
  Future<void> dispose() async {}
}
