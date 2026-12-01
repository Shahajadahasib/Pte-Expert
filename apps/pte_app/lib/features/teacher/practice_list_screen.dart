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
                    services: services,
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
  const _TypeTile({
    required this.services,
    required this.type,
    required this.items,
  });
  final AppServices services;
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
                    ? PracticeScreen(item: items.single, services: services)
                    : _TypeItemsScreen(
                        type: type,
                        items: items,
                        services: services,
                      ),
              ),
            ),
    );
  }
}

/// Difficulty bands from the author's estimate (not calibrated).
enum DifficultyBand { easier, medium, harder }

DifficultyBand? difficultyBand(double? d) => d == null
    ? null
    : d < 0.5
    ? DifficultyBand.easier
    : d <= 0.55
    ? DifficultyBand.medium
    : DifficultyBand.harder;

class _TypeItemsScreen extends StatefulWidget {
  const _TypeItemsScreen({
    required this.type,
    required this.items,
    required this.services,
  });
  final TaskType type;
  final List<Item> items;
  final AppServices services;

  @override
  State<_TypeItemsScreen> createState() => _TypeItemsScreenState();
}

class _TypeItemsScreenState extends State<_TypeItemsScreen> {
  String? _topic;
  DifficultyBand? _band;
  bool _retryOnly = false;

  @override
  Widget build(BuildContext context) {
    final history = widget.services.history;
    final retry = history.needsRetry();
    final topics = {for (final i in widget.items) i.topic}.toList()..sort();
    final shown = [
      for (final i in widget.items)
        if ((_topic == null || i.topic == _topic) &&
            (_band == null || difficultyBand(i.difficulty) == _band) &&
            (!_retryOnly || retry.contains(i.id)))
          i,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(taskSpecs[widget.type]!.displayName)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<String?>(
                  key: const ValueKey('filter-topic'),
                  value: _topic,
                  hint: const Text('All topics'),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('All topics'),
                    ),
                    for (final t in topics)
                      DropdownMenuItem(value: t, child: Text(t)),
                  ],
                  onChanged: (v) => setState(() => _topic = v),
                ),
                DropdownButton<DifficultyBand?>(
                  key: const ValueKey('filter-difficulty'),
                  value: _band,
                  hint: const Text('Any difficulty'),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('Any difficulty'),
                    ),
                    for (final b in DifficultyBand.values)
                      DropdownMenuItem(value: b, child: Text(b.name)),
                  ],
                  onChanged: (v) => setState(() => _band = v),
                ),
                FilterChip(
                  key: const ValueKey('filter-retry'),
                  label: Text(
                    'Retry incorrect (${retry.intersection({for (final i in widget.items) i.id}).length})',
                  ),
                  selected: _retryOnly,
                  onSelected: (v) => setState(() => _retryOnly = v),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Difficulty is the author\'s estimate, not a measured level.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          Expanded(
            child: shown.isEmpty
                ? const Center(child: Text('No questions match these filters.'))
                : ListView.separated(
                    itemCount: shown.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final it = shown[i];
                      final last = history.last(it.id);
                      return ListTile(
                        key: ValueKey('practice-${it.id}'),
                        title: Text('Question ${widget.items.indexOf(it) + 1}'),
                        subtitle: Text(
                          'Topic: ${it.topic}'
                          '${last == null ? '' : ' · last result ${last.points}/${last.maxPoints}'}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => PracticeScreen(
                                item: it,
                                services: widget.services,
                              ),
                            ),
                          );
                          if (mounted) setState(() {});
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
