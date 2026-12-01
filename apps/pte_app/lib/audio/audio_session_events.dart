import 'dart:async';

import 'package:audio_session/audio_session.dart';

import 'audio_types.dart';

/// Configures the platform audio session for spoken content and maps its
/// events (interruptions, headphones unplugged) to [AudioSystemEvent].
class AudioSessionEvents {
  AudioSessionEvents._(this._session);

  final AudioSession _session;
  final _events = StreamController<AudioSystemEvent>.broadcast();
  final _subs = <StreamSubscription<Object?>>[];

  static Future<AudioSessionEvents> create() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());
    final e = AudioSessionEvents._(session);
    e._subs
      ..add(
        session.interruptionEventStream.listen((ev) {
          e._events.add(
            ev.begin
                ? AudioSystemEvent.interruptionBegan
                : AudioSystemEvent.interruptionEnded,
          );
        }),
      )
      ..add(
        session.becomingNoisyEventStream.listen(
          (_) => e._events.add(AudioSystemEvent.becomingNoisy),
        ),
      );
    return e;
  }

  Stream<AudioSystemEvent> get events => _events.stream;

  /// Requests audio focus before playback. Returns false if refused (e.g.
  /// during a phone call).
  Future<bool> activate() => _session.setActive(true);

  Future<void> dispose() async {
    for (final s in _subs) {
      await s.cancel();
    }
    await _events.close();
  }
}
