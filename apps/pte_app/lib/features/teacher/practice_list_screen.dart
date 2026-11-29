import 'package:flutter/material.dart';
import 'package:pte_core/pte_core.dart';

import '../../app/app.dart';
import '../../content/item.dart';
import '../../widgets/items/item_view.dart';
import 'practice_screen.dart';

/// Honest availability of a task type in this build (doc 19 §2).
enum PracticeStatus { available, formCheckOnly, noQuestions, comingSoon }

PracticeStatus practiceStatus(TaskType t, int itemCount) {
  if (!supportedPracticeTypes.contains(t)) return PracticeStatus.comingSoon;
  if (itemCount == 0) return PracticeStatus.noQuestions;
  if (formOnlyScoringTypes.contains(t)) return PracticeStatus.formCheckOnly;
  return PracticeStatus.available;
}

String statusLabel(PracticeStatus s) => switch (s) {
  PracticeStatus.available => 'Available',
  PracticeStatus.formCheckOnly => 'Form check only',
  PracticeStatus.noQuestions => 'No questions yet',
  PracticeStatus.comingSoon => 'Coming soon',
};

/// Student-facing grouping: Speaking, Writing, Reading, Listening, with all 22
/// scored types (plus the unscored Personal Introduction) in official order.
const Map<String, List<TaskType>> practiceGroups = {
  'Speaking': [
    TaskType.readAloud,
    TaskType.repeatSentence,
    TaskType.describeImage,
    TaskType.retellLecture,
    TaskType.answerShortQuestion,
    TaskType.summarizeGroupDiscussion,
    TaskType.respondToSituation,
    TaskType.personalIntroduction,
  ],
  'Writing': [TaskType.summarizeWrittenText, TaskType.writeEssay],
  'Reading': [
    TaskType.readingWritingFillInBlanks,
    TaskType.readingMultipleChoiceMultiple,
    TaskType.reorderParagraphs,
    TaskType.readingFillInBlanks,
    TaskType.readingMultipleChoiceSingle,
  ],
  'Listening': [
    TaskType.summarizeSpokenText,
    TaskType.listeningMultipleChoiceMultiple,
    TaskType.listeningFillInBlanks,
    TaskType.highlightCorrectSummary,
    TaskType.listeningMultipleChoiceSingle,
    TaskType.selectMissingWord,
    TaskType.highlightIncorrectWords,
    TaskType.writeFromDictation,
  ],
};

class PracticeListScreen extends StatelessWidget {
  const PracticeListScreen({super.key, required this.services});
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Personal Teacher: Practice')),
      body: FutureBuilder<List<Item>>(
        future: services.content.allItems(),
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Could not load practice questions. Check your connection '
                  'and try again.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final items = snap.data;
          if (items == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            children: [
              for (final g in practiceGroups.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
                  child: Text(
                    g.key,
                    key: ValueKey('group-${g.key}'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                for (final t in g.value)
                  _TypeTile(
                    type: t,
                    items: items.where((i) => i.type == t).toList(),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _TypeTile extends StatelessWidget {
  const _TypeTile({required this.type, required this.items});
  final TaskType type;
  final List<Item> items;

  @override
  Widget build(BuildContext context) {
    final status = practiceStatus(type, items.length);
    final enabled =
        status == PracticeStatus.available ||
        status == PracticeStatus.formCheckOnly;
    final name = taskSpecs[type]!.displayName;
    return ListTile(
      key: ValueKey('type-${type.name}'),
      enabled: enabled,
      title: Text(
        type == TaskType.personalIntroduction ? '$name (unscored)' : name,
      ),
      subtitle: enabled ? Text('${items.length} question(s)') : null,
      trailing: enabled
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (status == PracticeStatus.formCheckOnly)
                  const Chip(label: Text('Form check only')),
                const Icon(Icons.chevron_right),
              ],
            )
          : Chip(
              key: ValueKey('status-${type.name}'),
              label: Text(statusLabel(status)),
            ),
      onTap: !enabled
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => items.length == 1
                    ? PracticeScreen(item: items.single)
                    : _TypeItemsScreen(type: type, items: items),
              ),
            ),
    );
  }
}

class _TypeItemsScreen extends StatelessWidget {
  const _TypeItemsScreen({required this.type, required this.items});
  final TaskType type;
  final List<Item> items;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(taskSpecs[type]!.displayName)),
    body: ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, i) => ListTile(
        key: ValueKey('practice-${items[i].id}'),
        title: Text('Question ${i + 1}'),
        subtitle: Text('Topic: ${items[i].topic}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => PracticeScreen(item: items[i])),
        ),
      ),
    ),
  );
}
