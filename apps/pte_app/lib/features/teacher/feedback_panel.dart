import 'package:flutter/material.dart';
import 'package:pte_core/pte_core.dart';

import '../../content/item.dart';
import '../../scoring/item_scorer.dart';
import 'listening_feedback.dart';

/// Explanation of a [FormIssue], structured as the brief requires:
/// what is wrong / why / how to fix / how to avoid it.
class IssueExplanation {
  const IssueExplanation(this.what, this.why, this.fix, this.avoid);
  final String what, why, fix, avoid;
}

IssueExplanation explainFormIssue(FormIssue issue, TaskType type) {
  final range = switch (type) {
    TaskType.summarizeWrittenText => '5-75',
    TaskType.writeEssay => '200-300',
    _ => '50-70',
  };
  return switch (issue) {
    FormIssue.tooFewWords => IssueExplanation(
      'Your response is shorter than the target length ($range words).',
      'Form is scored on length. Too short can lower Form, or make it 0, '
          'and a Form of 0 gives the whole item 0.',
      'Add another key idea from the source, or develop your point with a '
          'reason or example.',
      'Watch the word counter and plan enough content before you write.',
    ),
    FormIssue.tooManyWords => IssueExplanation(
      'Your response is longer than the target length ($range words).',
      'Going over the limit lowers Form, and far over makes it 0.',
      'Remove examples and repeated ideas. Keep only the main points.',
      'Plan your points first, and stop once each one is covered.',
    ),
    FormIssue.notOneSentence => const IssueExplanation(
      'Your summary contains more than one sentence.',
      'Summarize Written Text must be one single, complete sentence. '
          'Otherwise Form is 0 and the whole item scores 0.',
      'Join the ideas with connectors (although, while, which, so, and) and '
          'use only one full stop, at the end.',
      'Use a pattern such as "Although X, Y, so Z."',
    ),
    FormIssue.allCapitals => const IssueExplanation(
      'Your response is written in capital letters.',
      'Responses written in capitals get Form 0.',
      'Use normal sentence case.',
      'Check that Caps Lock is off before you start.',
    ),
    FormIssue.noPunctuation => const IssueExplanation(
      'Your response has no punctuation.',
      'Responses with no punctuation get Form 0.',
      'Add full stops and commas where sentences and clauses end.',
      'Re-read your text in the last minute only to check punctuation.',
    ),
    FormIssue.bulletsOnly => const IssueExplanation(
      'Your response is only a list of bullet points.',
      'Bullet-point-only responses get Form 0.',
      'Write connected sentences in paragraphs.',
      'Plan with bullets on the noteboard, but write prose in the box.',
    ),
    FormIssue.missingTerminalPunctuation => const IssueExplanation(
      'Your sentence does not end with a full stop.',
      'A complete sentence normally ends with terminal punctuation. We have '
          'not confirmed how strictly this is scored, so it is a warning.',
      'Finish the sentence with a full stop.',
      'Always end your summary with one full stop.',
    ),
    FormIssue.veryShortSentences => const IssueExplanation(
      'Most of your sentences are very short.',
      'Pearson penalises responses that consist only of very short '
          'sentences. The exact threshold is not published.',
      'Combine related short sentences using connectors and relative '
          'clauses.',
      'Aim for a mix of simple and complex sentences.',
    ),
  };
}

class FeedbackPanel extends StatelessWidget {
  const FeedbackPanel({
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
    final distractors = (expl['distractors'] as Map? ?? const {})
        .cast<String, String>();
    final obj = score.objective;
    final form = score.form;
    return Card(
      key: const ValueKey('feedback'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (obj != null) ...[
              Text(
                item.type == TaskType.writeFromDictation
                    ? 'Score (any order): ${obj.points} / ${obj.maxPoints}'
                    : 'Score: ${obj.points} / ${obj.maxPoints}',
                key: const ValueKey('score-text'),
                style: t.titleLarge,
              ),
              if ((item.type == TaskType.readingMultipleChoiceMultiple ||
                      item.type == TaskType.listeningMultipleChoiceMultiple) &&
                  obj.incorrectUnits.isNotEmpty)
                Text(
                  'Each wrong option cancelled one correct option '
                  '(negative marking, minimum 0).',
                ),
              const SizedBox(height: 8),
              if (expl['summary'] != null) Text(expl['summary'] as String),
              for (final u in [...obj.incorrectUnits])
                if (distractors[u] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Why $u is wrong: ${distractors[u]}'),
                  ),
            ],
            if (form != null) ...[
              const IncompleteScoringBanner(
                key: ValueKey('form-only-banner'),
                text:
                    'Form check only. This is not a writing score. Content, '
                    'grammar, vocabulary and the other traits are not '
                    'assessed yet.',
              ),
              const SizedBox(height: 8),
              Text(
                'Form: ${form.band} / ${form.maxBand}',
                key: const ValueKey('form-text'),
                style: t.titleLarge,
              ),
              TraitStatusList(type: item.type, formBand: form.band),
              Text('Words: ${form.wordCount}'),
              if (form.gatesItemToZero)
                const Text(
                  'Form 0 means this response would score 0 on every '
                  'trait.',
                ),
              for (final issue in [...form.issues, ...form.warnings])
                _IssueTile(
                  explanation: explainFormIssue(issue, item.type),
                  isWarning: form.warnings.contains(issue),
                ),

              if (item.modelAnswer != null) ...[
                const SizedBox(height: 8),
                Text('Model answer', style: t.titleSmall),
                Text(item.modelAnswer!),
              ],
              if (expl['summary'] != null) ...[
                const SizedBox(height: 8),
                Text(expl['summary'] as String),
              ],
            ],
            if (item.spec.section == Section.listening)
              ListeningFeedback(item: item, score: score, response: response),
            if (expl['strategy'] != null) ...[
              const SizedBox(height: 12),
              Text('Strategy', style: t.titleSmall),
              Text(expl['strategy'] as String),
            ],
          ],
        ),
      ),
    );
  }
}

class _IssueTile extends StatelessWidget {
  const _IssueTile({required this.explanation, required this.isWarning});
  final IssueExplanation explanation;
  final bool isWarning;

  @override
  Widget build(BuildContext context) => ExpansionTile(
    tilePadding: EdgeInsets.zero,
    leading: Icon(isWarning ? Icons.info_outline : Icons.error_outline),
    title: Text(explanation.what),
    children: [
      ListTile(
        dense: true,
        title: const Text('Why'),
        subtitle: Text(explanation.why),
      ),
      ListTile(
        dense: true,
        title: const Text('How to fix'),
        subtitle: Text(explanation.fix),
      ),
      ListTile(
        dense: true,
        title: const Text('Next time'),
        subtitle: Text(explanation.avoid),
      ),
    ],
  );
}

/// Prominent label for results that are not a complete assessment (TD-09).
class IncompleteScoringBanner extends StatelessWidget {
  const IncompleteScoringBanner({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: scheme.onTertiaryContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: scheme.onTertiaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}

/// Every Pearson trait for the task with its status in this build. Only Form
/// is assessed; the rest are explicitly "not assessed yet". No total is shown.
class TraitStatusList extends StatelessWidget {
  const TraitStatusList({
    super.key,
    required this.type,
    required this.formBand,
  });
  final TaskType type;
  final int formBand;

  static String traitName(Trait t) => switch (t) {
    Trait.content => 'Content',
    Trait.form => 'Form',
    Trait.pronunciation => 'Pronunciation',
    Trait.oralFluency => 'Oral fluency',
    Trait.grammar => 'Grammar',
    Trait.vocabulary => 'Vocabulary',
    Trait.vocabularyRange => 'Vocabulary range',
    Trait.spelling => 'Spelling',
    Trait.developmentStructureCoherence =>
      'Development, structure and coherence',
    Trait.generalLinguisticRange => 'General linguistic range',
  };

  @override
  Widget build(BuildContext context) {
    final traits = taskSpecs[type]!.traitMax;
    return Column(
      key: const ValueKey('trait-status'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final e in traits.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Icon(
                  e.key == Trait.form
                      ? Icons.check_circle
                      : Icons.remove_circle_outline,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Expanded(child: Text(traitName(e.key))),
                Text(
                  e.key == Trait.form
                      ? '$formBand / ${e.value}'
                      : 'not assessed yet (0–${e.value})',
                ),
              ],
            ),
          ),
      ],
    );
  }
}
