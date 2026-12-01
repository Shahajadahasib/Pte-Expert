import 'dart:async';

import 'package:flutter/foundation.dart';

import 'audio_backend.dart';
import 'audio_cache.dart';
import 'audio_types.dart';

/// Owns one prompt's playback and enforces its [AudioPolicy].
///
/// Exam rules (D-07, Pearson: audio autoplays once): no pause, seek, replay
/// or speed; after an interruption playback pauses, the interruption is
/// counted (and flagged on the result), and the candidate may continue from
/// the same position. It never restarts.
class AudioController extends ChangeNotifier {
  AudioController({
    required this.source,
    required this.policy,
    required AudioBackend backend,
    required AudioResolver resolver,
    required Future<bool> Function(AudioController) acquire,
    required void Function(AudioController) release,
    void Function(AudioController)? claim,
  }) : _backend = backend,
       _claim = claim ?? ((_) {}),
       _resolver = resolver,
       _acquire = acquire,
       _release = release {
    _subs
      ..add(
        _backend.positions.listen((p) {
          if (_state.status == AudioStatus.playing) {
            _set(_state.copyWith(position: p));
          }
        }),
      )
      ..add(_backend.completions.listen((_) => _onCompleted()))
      ..add(_backend.errors.listen(_onPlaybackError));
  }

  final AudioSourceRef source;
  final AudioPolicy policy;
  final AudioBackend _backend;
  final AudioResolver _resolver;
  final Future<bool> Function(AudioController) _acquire;
  final void Function(AudioController) _release;

  /// Registers this controller to receive system events (e.g. during the
  /// exam countdown, before audio focus is requested).
  final void Function(AudioController) _claim;
  final _subs = <StreamSubscription<Object?>>[];

  AudioState _state = const AudioState();
  AudioState get state => _state;
  Timer? _countdownTimer;
  bool _disposed = false;
  bool _starting = false;
  Future<void>? _loading;

  bool get isDisposed => _disposed;

  void _set(AudioState s) {
    if (_disposed) return;
    _state = s;
    notifyListeners();
  }

  // ------------------------------------------------------------- loading
  /// Loads (and, for remote sources, downloads) the audio. Safe to call
  /// repeatedly: concurrent calls share one load.
  Future<void> load() =>
      _loading ??= _load().whenComplete(() => _loading = null);

  Future<void> _load() async {
    if (_disposed) return;
    final s = _state.status;
    if (s != AudioStatus.idle && s != AudioStatus.error) return;
    final resumeAt = _state.playsStarted > 0 ? _state.position : null;
    _set(_state.copyWith(status: AudioStatus.loading, error: () => null));
    try {
      final resolved = await _resolver.resolve(source);
      if (_disposed) return;
      final duration = await _backend.load(resolved);
      if (_disposed) return;
      if (resumeAt != null) await _backend.seek(resumeAt);
      _set(
        _state.copyWith(
          status: resumeAt == null ? AudioStatus.ready : AudioStatus.paused,
          duration: duration ?? source.durationHint,
          // A retry after a failure part-way through an exam prompt
          // continues from where it stopped (never from the start).
          awaitingResume: resumeAt != null && policy.isExam,
        ),
      );
      if (policy.autoplay && resumeAt == null) _startCountdown(policy.preDelay);
    } on Object catch (e) {
      if (_disposed) return;
      _set(
        _state.copyWith(
          status: AudioStatus.error,
          error: () => e is AudioUnavailable
              ? e.message
              : 'The audio could not be loaded.',
        ),
      );
    }
  }

  /// After a load failure. In exams this is allowed: the prompt has not been
  /// heard (or continues from where it stopped), so it is not a replay.
  Future<void> retry() async {
    if (_state.status == AudioStatus.error) await load();
  }

  // ------------------------------------------------------------- countdown
  void _startCountdown(Duration d) {
    _countdownTimer?.cancel();
    if (d <= Duration.zero) {
      unawaited(_start(fresh: true));
      return;
    }
    _claim(this);
    _set(_state.copyWith(status: AudioStatus.countdown, countdown: () => d));
    var left = d;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      left -= const Duration(seconds: 1);
      if (left <= Duration.zero) {
        t.cancel();
        _set(_state.copyWith(countdown: () => null));
        unawaited(_start(fresh: true));
      } else {
        _set(_state.copyWith(countdown: () => left));
      }
    });
  }

  // ------------------------------------------------------------- playback
  /// Practice: starts (or replays after completion). Exam: ignored — exam
  /// audio starts by itself after the countdown.
  Future<void> play() async {
    if (!policy.userControls) return;
    switch (_state.status) {
      case AudioStatus.ready:
        await _start(fresh: true);
      case AudioStatus.paused:
        await _start(fresh: false);
      case AudioStatus.completed:
        await replay();
      case AudioStatus.idle:
      case AudioStatus.error:
        await load();
        if (_state.status == AudioStatus.ready) await _start(fresh: true);
      case AudioStatus.loading:
      case AudioStatus.countdown:
      case AudioStatus.playing:
        return; // duplicate request
    }
  }

  Future<void> pause() async {
    if (!policy.userControls || _state.status != AudioStatus.playing) return;
    await _backend.pause();
    _set(_state.copyWith(status: AudioStatus.paused));
  }

  Future<void> replay() async {
    if (!policy.userControls) return;
    final s = _state.status;
    if (s == AudioStatus.loading || s == AudioStatus.error) return;
    if (s == AudioStatus.playing) await _backend.pause();
    await _backend.seek(Duration.zero);
    _set(_state.copyWith(position: Duration.zero, status: AudioStatus.ready));
    await _start(fresh: true);
  }

  Future<void> seek(Duration to) async {
    if (!policy.userControls) return;
    final d = _state.duration;
    final clamped = to.isNegative
        ? Duration.zero
        : (d != null && to > d ? d : to);
    await _backend.seek(clamped);
    _set(_state.copyWith(position: clamped));
  }

  static const speeds = [0.75, 1.0, 1.25];

  Future<void> setSpeed(double speed) async {
    if (!policy.speedControl || !speeds.contains(speed)) return;
    await _backend.setSpeed(speed);
    _set(_state.copyWith(speed: speed));
  }

  /// Exam: continue after an interruption, from the same position.
  Future<void> resume() async {
    if (!_state.awaitingResume) return;
    _set(_state.copyWith(awaitingResume: false));
    if (_state.playsStarted == 0) {
      _startCountdown(_state.countdown ?? Duration.zero);
    } else {
      await _start(fresh: false);
    }
  }

  Future<void> _start({required bool fresh}) async {
    if (_disposed || _starting || _state.status == AudioStatus.playing) return;
    final max = policy.maxPlays;
    if (fresh && max != null && _state.playsStarted >= max) return;
    _starting = true;
    try {
      if (!await _acquire(this)) {
        // Audio focus refused (e.g. during a phone call).
        _interrupt();
        return;
      }
      if (_disposed) return;
      await _backend.play();
      _set(
        _state.copyWith(
          status: AudioStatus.playing,
          playsStarted: fresh ? _state.playsStarted + 1 : null,
        ),
      );
    } on Object catch (_) {
      _set(
        _state.copyWith(
          status: AudioStatus.error,
          error: () => 'Playback could not start.',
        ),
      );
    } finally {
      _starting = false;
    }
  }

  void _onCompleted() {
    if (_state.status != AudioStatus.playing) return;
    _release(this);
    _set(
      _state.copyWith(
        status: AudioStatus.completed,
        position: _state.duration ?? _state.position,
      ),
    );
  }

  void _onPlaybackError(Object _) {
    final wasPlaying = _state.status == AudioStatus.playing;
    _release(this);
    _set(
      _state.copyWith(
        status: AudioStatus.error,
        interruptions: wasPlaying && policy.isExam
            ? _state.interruptions + 1
            : null,
        error: () => 'Playback stopped unexpectedly.',
      ),
    );
  }

  // ------------------------------------------------------------- system
  /// Called by AudioService for calls, other apps, headphones removed and
  /// backgrounding. Interruption *ended* never restarts audio by itself
  /// (D-07); the user continues explicitly.
  void onSystemEvent(AudioSystemEvent e) {
    if (_disposed || e == AudioSystemEvent.interruptionEnded) return;
    final s = _state.status;
    if (s == AudioStatus.playing || s == AudioStatus.countdown) _interrupt();
  }

  void _interrupt() {
    final wasCountdown = _state.status == AudioStatus.countdown;
    _countdownTimer?.cancel();
    if (!wasCountdown) unawaited(_backend.pause());
    _release(this);
    _set(
      _state.copyWith(
        status: wasCountdown ? AudioStatus.ready : AudioStatus.paused,
        interruptions: _state.interruptions + 1,
        awaitingResume: policy.isExam,
      ),
    );
  }

  /// Another controller took over playback (only one plays at a time).
  Future<void> yieldTo(AudioController other) async {
    if (_state.status == AudioStatus.playing) {
      await _backend.pause();
      _set(_state.copyWith(status: AudioStatus.paused));
    }
  }

  /// Stops playback and frees the player (e.g. the question changed or its
  /// time ran out). No events are delivered afterwards.
  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _countdownTimer?.cancel();
    _release(this);
    // Stop first, synchronously started, so audio ends immediately.
    final stopped = _backend.stop().catchError((Object _) {});
    for (final s in _subs) {
      await s.cancel();
    }
    super.dispose();
    await stopped;
    await _backend.dispose();
  }
}
