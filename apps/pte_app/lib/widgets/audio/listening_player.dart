import 'package:flutter/material.dart';

import '../../audio/audio_controller.dart';
import '../../audio/audio_types.dart';

/// Audio status bar for a listening prompt.
///
/// Exam: status and progress only (no play, pause, seek, replay or speed).
/// The only buttons are "Continue audio" after an interruption (continues
/// from the same position; the interruption is flagged on the result) and
/// "Try again" when the audio could not load.
/// Practice: play/pause, replay, seek and speed.
class ListeningPlayer extends StatelessWidget {
  const ListeningPlayer({
    super.key,
    required this.controller,
    required this.exam,
  });

  final AudioController controller;
  final bool exam;

  static String fmt(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  String _statusText(AudioState s) => switch (s.status) {
    AudioStatus.idle || AudioStatus.loading => 'Loading audio…',
    AudioStatus.ready => exam ? 'Starting…' : 'Ready',
    AudioStatus.countdown => 'Beginning in ${s.countdown?.inSeconds ?? 0} s',
    AudioStatus.playing => 'Playing',
    AudioStatus.paused => s.awaitingResume ? 'Audio interrupted' : 'Paused',
    AudioStatus.completed => 'Completed',
    AudioStatus.error => s.error ?? 'Audio error',
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final s = controller.state;
        final scheme = Theme.of(context).colorScheme;
        final total = s.duration;
        final progress = total == null || total == Duration.zero
            ? null
            : (s.position.inMilliseconds / total.inMilliseconds).clamp(
                0.0,
                1.0,
              );
        return Card(
          key: const ValueKey('listening-player'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      s.status == AudioStatus.playing
                          ? Icons.volume_up
                          : Icons.headphones,
                      color: s.status == AudioStatus.error
                          ? scheme.error
                          : null,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _statusText(s),
                        key: const ValueKey('audio-status'),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    if (total != null)
                      Text('${fmt(s.position)} / ${fmt(total)}'),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: s.status == AudioStatus.loading ? null : progress ?? 0,
                ),
                if (controller.source.synthetic)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Synthetic voice (text-to-speech), not a human recording.',
                      key: const ValueKey('synthetic-label'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                if (s.awaitingResume) ...[
                  const SizedBox(height: 8),
                  Text(
                    exam
                        ? 'The audio was interrupted. It will continue from '
                              'where it stopped. The interruption is noted on '
                              'your result.'
                        : 'The audio was interrupted.',
                  ),
                  const SizedBox(height: 4),
                  FilledButton.icon(
                    key: const ValueKey('audio-resume'),
                    onPressed: controller.resume,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Continue audio'),
                  ),
                ],
                if (s.status == AudioStatus.error)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: OutlinedButton.icon(
                      key: const ValueKey('audio-retry'),
                      onPressed: controller.retry,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try again'),
                    ),
                  ),
                if (!exam) _PracticeControls(controller: controller, state: s),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PracticeControls extends StatelessWidget {
  const _PracticeControls({required this.controller, required this.state});
  final AudioController controller;
  final AudioState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final canPlay =
        s.status != AudioStatus.loading &&
        s.status != AudioStatus.error &&
        s.status != AudioStatus.idle;
    final total = s.duration;
    return Column(
      children: [
        if (total != null && total > Duration.zero)
          Slider(
            key: const ValueKey('audio-seek'),
            value: s.position.inMilliseconds
                .clamp(0, total.inMilliseconds)
                .toDouble(),
            max: total.inMilliseconds.toDouble(),
            onChanged: canPlay
                ? (v) => controller.seek(Duration(milliseconds: v.round()))
                : null,
          ),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            IconButton.filled(
              key: const ValueKey('audio-play'),
              tooltip: s.status == AudioStatus.playing ? 'Pause' : 'Play',
              onPressed: !canPlay
                  ? null
                  : s.status == AudioStatus.playing
                  ? controller.pause
                  : controller.play,
              icon: Icon(
                s.status == AudioStatus.playing
                    ? Icons.pause
                    : Icons.play_arrow,
              ),
            ),
            IconButton(
              key: const ValueKey('audio-replay'),
              tooltip: 'Replay from the start',
              onPressed: canPlay ? controller.replay : null,
              icon: const Icon(Icons.replay),
            ),
            for (final sp in AudioController.speeds)
              ChoiceChip(
                key: ValueKey('speed-$sp'),
                label: Text('${sp}x'),
                selected: s.speed == sp,
                onSelected: canPlay ? (_) => controller.setSpeed(sp) : null,
              ),
          ],
        ),
      ],
    );
  }
}
