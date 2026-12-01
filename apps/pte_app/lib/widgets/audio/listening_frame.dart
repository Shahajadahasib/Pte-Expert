import 'package:flutter/material.dart';
import 'package:pte_core/pte_core.dart';

import '../../audio/audio_controller.dart';
import '../../audio/audio_service.dart';
import '../../audio/audio_types.dart';
import '../../content/item.dart';
import 'listening_player.dart';

/// Owns the audio of one listening item for as long as the item is shown.
/// Leaving the item (next question, time expired, back) disposes it, which
/// stops playback immediately.
class ListeningFrame extends StatefulWidget {
  const ListeningFrame({
    super.key,
    required this.item,
    required this.audio,
    required this.exam,
    required this.child,
    this.onInterrupted,
  });

  final Item item;
  final AudioService audio;
  final bool exam;
  final Widget child;

  /// Called whenever a new interruption is recorded (exam flag, D-07).
  final VoidCallback? onInterrupted;

  @override
  State<ListeningFrame> createState() => _ListeningFrameState();
}

class _ListeningFrameState extends State<ListeningFrame> {
  AudioController? _c;
  int _interruptions = 0;

  @override
  void initState() {
    super.initState();
    final ref = AudioSourceRef.fromContent(widget.item.content);
    if (ref == null) return;
    final policy = widget.exam
        ? AudioPolicy.exam(
            // Only the pauses Pearson states; otherwise audio starts once
            // ready (docs/16).
            preDelay: preAudioPause[widget.item.type] ?? Duration.zero,
          )
        : AudioPolicy.practice;
    _c = widget.audio.controller(ref, policy)..addListener(_onAudio);
    _c!.load();
  }

  void _onAudio() {
    final n = _c!.state.interruptions;
    if (n > _interruptions) {
      _interruptions = n;
      widget.onInterrupted?.call();
    }
  }

  @override
  void dispose() {
    _c?.removeListener(_onAudio);
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (c == null)
          const Card(
            key: ValueKey('audio-missing'),
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text('The audio for this question is missing.'),
            ),
          )
        else
          ListeningPlayer(controller: c, exam: widget.exam),
        const SizedBox(height: 12),
        widget.child,
      ],
    );
  }
}
