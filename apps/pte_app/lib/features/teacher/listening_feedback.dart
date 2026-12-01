import 'package:flutter/material.dart';
import 'package:pte_core/pte_core.dart';

import '../../content/item.dart';
import '../../scoring/item_scorer.dart';
import '../../scoring/word_feedback.dart';

/// Listening-specific feedback shown in practice after "Check" (FT2-C):
/// per-gap spelling, word-level dictation diff, highlight corrections and
/// the transcript. Never shown in Examination Mode.
class ListeningFeedback extends StatelessWidget {
  const ListeningFeedback({
    super.key,
    required this.item,
    required this.score,
    required this.response,
  });

  final Item item;
  final LocalScore score;
  final Map<String, Object?> response;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final expl = item.explanation ?? const {};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (item.type == TaskType.listeningFillInBlanks) _gaps(context),
        if (item.type == TaskType.writeFromDictation) _dictation(context),
        if (item.type == TaskType.highlightIncorrectWords) _highlights(context),
        if (expl['key_points'] is List) ...[
          const SizedBox(height: 8),
          Text('Key points in the lecture', style: t.titleSmall),
          for (final p in (expl['key_points'] as List).cast<String>())
            Text('• $p'),
        ],
        if (expl['transcript'] is String)
          ExpansionTile(
            key: const ValueKey('transcript'),
            tilePadding: EdgeInsets.zero,
            title: const Text('Transcript'),
            children: [
              SelectableText(
                expl['transcript'] as String,
                key: const ValueKey('transcript-text'),
              ),
            ],
          ),
      ],
    );
  }

  Widget _gaps(BuildContext context) {
    final keys = [
      for (final b in (item.answerKey?['blanks'] as List? ?? const []))
        (b as List).cast<String>(),
    ];
    final given = ((response['blanks'] as List?) ?? const []).cast<String?>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < keys.length; i++)
          Builder(
            builder: (context) {
              final typed = i < given.length ? given[i] : null;
              final expected = keys[i].first;
              final ok =
                  typed != null &&
                  keys[i].map(normaliseToken).contains(normaliseToken(typed));
              final label = ok
                  ? 'correct'
                  : typed == null
                  ? 'missing: the word was "$expected"'
                  : isCloseSpelling(expected, typed)
                  ? 'spelling: you typed "$typed", correct spelling "$expected"'
                  : 'wrong word: you typed "$typed", the speaker said "$expected"';
              return Text(
                'Gap ${i + 1}: $label',
                key: ValueKey('gap-feedback-$i'),
              );
            },
          ),
        const Text(
          'Each gap scores only when spelled exactly right. Spelling is not '
          'corrected for you in the test.',
        ),
      ],
    );
  }

  Widget _dictation(BuildContext context) {
    final ref = item.answerKey?['reference'] as String? ?? '';
    final fb = dictationFeedback(ref, response['text'] as String? ?? '');
    final ordered = score.orderSensitive;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (ordered != null)
          Text(
            'In order: ${ordered.points} / ${ordered.maxPoints}',
            key: const ValueKey('wfd-ordered'),
          ),
        const Text(
          'Two results are shown because Pearson does not publish whether '
          'word order affects this score. The first counts each correct '
          'word anywhere; "In order" counts only words in the right order. '
          'Both are our assumptions, not Pearson scores.',
          key: ValueKey('wfd-assumption'),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (i, w) in fb.words.indexed)
              Chip(
                key: ValueKey('wfd-word-$i'),
                backgroundColor: switch (w.status) {
                  WordStatus.correct => Colors.green.shade100,
                  WordStatus.misspelled => Colors.orange.shade100,
                  WordStatus.missing => Colors.red.shade100,
                },
                label: Text(switch (w.status) {
                  WordStatus.correct => w.expected,
                  WordStatus.misspelled => '${w.typed} → ${w.expected}',
                  WordStatus.missing => '(missing) ${w.expected}',
                }),
              ),
          ],
        ),
        if (fb.extra.isNotEmpty)
          Text(
            'Extra words: ${fb.extra.join(', ')}',
            key: const ValueKey('wfd-extra'),
          ),
      ],
    );
  }

  Widget _highlights(BuildContext context) {
    final corrections = ((item.explanation?['corrections'] as Map?) ?? const {})
        .cast<String, String>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Each correct highlight scores 1 and each wrong highlight takes 1 '
          'away (minimum 0).',
        ),
        for (final e in corrections.entries)
          Text('Shown → spoken: ${e.value}', key: ValueKey('hiw-fix-${e.key}')),
      ],
    );
  }
}

/// Short labels of what went wrong, stored in the practice history.
List<String> mistakeLabels(
  Item item,
  LocalScore score,
  Map<String, Object?> response,
) {
  final obj = score.objective;
  if (obj == null) return const [];
  switch (item.type) {
    case TaskType.writeFromDictation:
      final fb = dictationFeedback(
        item.answerKey?['reference'] as String? ?? '',
        response['text'] as String? ?? '',
      );
      return [
        for (final w in fb.words)
          if (w.status == WordStatus.missing)
            'missing "${w.expected}"'
          else if (w.status == WordStatus.misspelled)
            'spelling "${w.typed}" → "${w.expected}"',
      ];
    case TaskType.listeningFillInBlanks:
      final keys = (item.answerKey?['blanks'] as List? ?? const []);
      final given = ((response['blanks'] as List?) ?? const []).cast<String?>();
      return [
        for (final i in obj.missedUnits.whereType<int>())
          if (i < keys.length)
            (i < given.length &&
                    given[i] != null &&
                    isCloseSpelling(
                      (keys[i] as List).first as String,
                      given[i]!,
                    ))
                ? 'spelling "${given[i]}" → "${(keys[i] as List).first}"'
                : 'gap ${i + 1}: "${(keys[i] as List).first}"',
      ];
    default:
      return [
        for (final u in obj.incorrectUnits) 'chose $u',
        for (final u in obj.missedUnits) 'missed $u',
      ];
  }
}
