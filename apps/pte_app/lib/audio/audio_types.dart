/// Shared types for the audio service (FT2-A). See docs/21-audio-architecture.md.
library;

/// Where a prompt's audio lives. `asset:` (bundled) or `https:`/`http:`
/// (remote, downloaded into the cache before playback).
class AudioSourceRef {
  const AudioSourceRef({
    required this.uri,
    this.synthetic = true,
    this.voice,
    this.durationHint,
  });

  /// e.g. `asset:assets/audio/lfib-0001.mp3` or `https://…/x.mp3`.
  final String uri;

  /// True for text-to-speech audio; false for human recordings. Shown in
  /// practice so synthetic audio is never mistaken for a human recording.
  final bool synthetic;
  final String? voice;
  final Duration? durationHint;

  bool get isAsset => uri.startsWith('asset:');
  bool get isRemote => uri.startsWith('https:') || uri.startsWith('http:');
  String get assetPath => uri.substring('asset:'.length);

  /// Reads `content['audio']` of a listening item.
  static AudioSourceRef? fromContent(Map<String, Object?> content) {
    final a = content['audio'];
    if (a is! Map) return null;
    final uri = a['uri'];
    if (uri is! String || uri.isEmpty) return null;
    final ms = a['duration_ms'];
    return AudioSourceRef(
      uri: uri,
      synthetic: a['synthetic'] != false,
      voice: a['voice'] as String?,
      durationHint: ms is int ? Duration(milliseconds: ms) : null,
    );
  }
}

/// A source after cache resolution: what the backend actually opens.
class ResolvedAudio {
  const ResolvedAudio.asset(this.path) : kind = ResolvedKind.asset;
  const ResolvedAudio.file(this.path) : kind = ResolvedKind.file;
  const ResolvedAudio.url(this.path) : kind = ResolvedKind.url;
  final ResolvedKind kind;
  final String path;
  @override
  String toString() => 'ResolvedAudio(${kind.name}: $path)';
}

enum ResolvedKind { asset, file, url }

enum AudioStatus {
  idle,
  loading,
  ready,

  /// Exam: the pre-audio pause before automatic playback.
  countdown,
  playing,
  paused,
  completed,
  error,
}

/// Rules for one playback context (practice vs exam).
class AudioPolicy {
  const AudioPolicy({
    required this.autoplay,
    required this.preDelay,
    required this.maxPlays,
    required this.userControls,
    required this.speedControl,
  });

  /// Practice: user starts, pauses, seeks, replays, and changes speed.
  static const practice = AudioPolicy(
    autoplay: false,
    preDelay: Duration.zero,
    maxPlays: null,
    userControls: true,
    speedControl: true,
  );

  /// Exam: plays automatically once after [preDelay]; no pause, seek, replay
  /// or speed controls. After an interruption the candidate may continue
  /// from the same position (never restart): D-07.
  const AudioPolicy.exam({required this.preDelay})
    : autoplay = true,
      maxPlays = 1,
      userControls = false,
      speedControl = false;

  final bool autoplay;
  final Duration preDelay;
  final int? maxPlays;
  final bool userControls;
  final bool speedControl;

  bool get isExam => maxPlays != null;
}

/// Immutable snapshot shown by the UI.
class AudioState {
  const AudioState({
    this.status = AudioStatus.idle,
    this.position = Duration.zero,
    this.duration,
    this.speed = 1.0,
    this.playsStarted = 0,
    this.interruptions = 0,
    this.countdown,
    this.error,
    this.awaitingResume = false,
  });

  final AudioStatus status;
  final Duration position;
  final Duration? duration;
  final double speed;

  /// Number of times playback was started from the beginning.
  final int playsStarted;

  /// Interruptions (calls, other apps, headphones removed, backgrounding).
  /// In exams these are recorded and flagged on the result (D-07).
  final int interruptions;
  final Duration? countdown;
  final String? error;

  /// Exam: paused by an interruption; the candidate may continue.
  final bool awaitingResume;

  bool get interrupted => interruptions > 0;

  AudioState copyWith({
    AudioStatus? status,
    Duration? position,
    Duration? duration,
    double? speed,
    int? playsStarted,
    int? interruptions,
    Duration? Function()? countdown,
    String? Function()? error,
    bool? awaitingResume,
  }) => AudioState(
    status: status ?? this.status,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    speed: speed ?? this.speed,
    playsStarted: playsStarted ?? this.playsStarted,
    interruptions: interruptions ?? this.interruptions,
    countdown: countdown == null ? this.countdown : countdown(),
    error: error == null ? this.error : error(),
    awaitingResume: awaitingResume ?? this.awaitingResume,
  );
}

/// System audio events (from audio_session in the app, fakes in tests).
enum AudioSystemEvent {
  /// Another app or a call took the audio focus.
  interruptionBegan,

  /// The interruption ended.
  interruptionEnded,

  /// Headphones / Bluetooth device disconnected (route change).
  becomingNoisy,

  /// The app went to the background.
  backgrounded,
}
