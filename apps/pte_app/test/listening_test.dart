// FT2-B/C: listening item screens in practice (controls, transcript after
// Check, word-level feedback, history) and exam policy (no controls, no
// transcript, autoplay after the stated pause).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pte_app/app/app.dart';
import 'package:pte_app/audio/audio_service.dart';
import 'package:pte_app/audio/audio_types.dart';
import 'package:pte_app/content/item.dart';
import 'package:pte_app/features/teacher/practice_history.dart';
import 'package:pte_app/features/teacher/practice_screen.dart';
import 'package:pte_app/scoring/item_scorer.dart';
import 'package:pte_app/scoring/word_feedback.dart';
import 'package:pte_app/widgets/items/item_view.dart';
import 'package:pte_core/pte_core.dart';

import 'audio/fakes.dart';
import 'helpers.dart';

Item byType(TaskType t) => loadListeningItems().firstWhere((i) => i.type == t);

void main() {
  late List<FakeBackend> backends;
  late StreamController<AudioSystemEvent> system;
  late AudioService audio;

  setUp(() {
    backends = [];
    system = StreamController<AudioSystemEvent>.broadcast(sync: true);
    audio = AudioService(
      backendFactory: () {
        final b = FakeBackend();
        backends.add(b);
        return b;
      },
      resolver: FakeResolver(),
      systemEvents: system.stream,
      observeLifecycle: false,
    );
  });

  Future<AppServices> services() async {
    final base = await testServices(listening: true);
    return AppServices(
      settings: base.settings,
      content: base.content,
      examStore: base.examStore,
      audio: audio,
      history: PracticeHistory.memory(),
    );
  }

  group('bank', () {
    final items = loadListeningItems();

    test(
      '40 original items, 5 per listening type, synthetic audio labelled',
      () {
        expect(items, hasLength(40));
        for (final t in practiceTypes) {
          expect(items.where((i) => i.type == t), hasLength(5), reason: '$t');
        }
        for (final i in items) {
          final a = AudioSourceRef.fromContent(i.content)!;
          expect(a.synthetic, isTrue);
          expect(a.isAsset, isTrue);
          expect(i.licence, 'original');
          expect(i.reviewStatus, 'automated-checks-only'); // not human-reviewed
        }
      },
    );

    test('transcripts are never in item content (exam payload)', () {
      for (final i in items) {
        expect(i.content.containsKey('transcript'), isFalse, reason: i.id);
        expect(i.forExam().explanation, isNull);
        expect(i.forExam().answerKey, isNull);
      }
    });

    test('every answer key scores full marks; empty answers score 0', () {
      for (final i in items) {
        if (i.type == TaskType.summarizeSpokenText) continue;
        final key = i.answerKey!;
        final perfect = switch (i.type) {
          TaskType.listeningMultipleChoiceMultiple ||
          TaskType.listeningMultipleChoiceSingle ||
          TaskType.highlightCorrectSummary ||
          TaskType.selectMissingWord => {'selected': key['correct']},
          TaskType.listeningFillInBlanks => {
            'blanks': [
              for (final b in key['blanks'] as List) (b as List).first,
            ],
          },
          TaskType.highlightIncorrectWords => {'highlighted': key['errors']},
          TaskType.writeFromDictation => {'text': key['reference']},
          _ => throw StateError('$i'),
        };
        final s = scoreLocally(i, perfect).objective!;
        expect(s.points, s.maxPoints, reason: i.id);
        expect(scoreLocally(i, const {}).objective!.points, 0, reason: i.id);
      }
    });

    test(
      'audio files exist for every item and lengths follow Pearson ranges',
      () {
        for (final i in items) {
          final a = AudioSourceRef.fromContent(i.content)!;
          expect(
            fileExists(a.assetPath),
            isTrue,
            reason: '${i.id} audio missing',
          );
          final r = listeningPromptSeconds[i.type]!;
          final secs = a.durationHint!.inMilliseconds / 1000;
          expect(
            secs >= r.min && secs <= r.max,
            isTrue,
            reason: '${i.id}: $secs s not in ${r.min}-${r.max}',
          );
        }
      },
    );

    test('HIW display and spoken texts align word for word', () {
      for (final i in items.where(
        (i) => i.type == TaskType.highlightIncorrectWords,
      )) {
        final shown = (i.content['display_text'] as String).split(' ');
        final spoken = (i.explanation!['transcript'] as String).split(' ');
        expect(shown.length, spoken.length, reason: i.id);
      }
    });
  });

  group('exam policy', () {
    testWidgets('no playback controls, no transcript; autoplays after the '
        'stated pause (MCSA 5 s)', (tester) async {
      final item = byType(TaskType.listeningMultipleChoiceSingle).forExam();
      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: ItemView(
              item: item,
              response: const {},
              onChanged: (_) {},
              audio: audio,
              examAudio: true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Beginning in 5 s'), findsOneWidget);
      for (final k in [
        'audio-play',
        'audio-replay',
        'audio-seek',
        'speed-1.25',
      ]) {
        expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
      }
      expect(find.byKey(const ValueKey('transcript')), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(find.text('Playing'), findsOneWidget);
      expect(backends.single.count('play'), 1);
      await tester.pumpWidget(const SizedBox()); // leave the question
      await tester.pump();
      expect(backends.single.playing, isFalse);
    });

    testWidgets('types without a stated pause start when ready (WFD)', (
      tester,
    ) async {
      final item = byType(TaskType.writeFromDictation).forExam();
      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: ItemView(
              item: item,
              response: const {},
              onChanged: (_) {},
              audio: audio,
              examAudio: true,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Playing'), findsOneWidget);
    });

    testWidgets('interruption is reported once and offers Continue', (
      tester,
    ) async {
      var flagged = 0;
      final item = byType(TaskType.writeFromDictation).forExam();
      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: ItemView(
              item: item,
              response: const {},
              onChanged: (_) {},
              audio: audio,
              examAudio: true,
              onAudioInterrupted: () => flagged++,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      system.add(AudioSystemEvent.interruptionBegan);
      await tester.pump();
      expect(flagged, 1);
      expect(find.byKey(const ValueKey('audio-resume')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('audio-resume')));
      await tester.pump();
      expect(find.text('Playing'), findsOneWidget);
    });
  });

  group('practice', () {
    testWidgets('controls work; transcript only after Check', (tester) async {
      useTallScreen(tester);
      final s = await services();
      final item = byType(TaskType.listeningMultipleChoiceSingle);
      await tester.pumpWidget(wrap(PracticeScreen(item: item, services: s)));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('synthetic-label')), findsOneWidget);
      expect(find.byKey(const ValueKey('transcript')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('audio-play')));
      await tester.pump();
      expect(find.text('Playing'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('speed-0.75')));
      await tester.pump();
      expect(backends.single.calls, contains('speed:0.75'));
      await tester.tap(find.byKey(const ValueKey('audio-replay')));
      await tester.pump();
      expect(backends.single.calls, contains('seek:0'));
      await tester.tap(find.byKey(const ValueKey('option-A')));
      await tester.tap(find.byKey(const ValueKey('check')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('transcript')), findsOneWidget);
      expect(s.history.attempts(item.id), hasLength(1));
    });

    testWidgets('dictation: word-level feedback and both scores', (
      tester,
    ) async {
      useTallScreen(tester);
      final s = await services();
      final item = byType(TaskType.writeFromDictation);
      await tester.pumpWidget(wrap(PracticeScreen(item: item, services: s)));
      await tester.pumpAndSettle();
      // Reference: "The library will extend its opening hours during the
      // examination period."
      await tester.enterText(
        find.byKey(const ValueKey('dictation-field')),
        'the libary will extend opening hours during examination the period',
      );
      await tester.tap(find.byKey(const ValueKey('check')));
      await tester.pumpAndSettle();
      expect(find.text('libary → library'), findsOneWidget);
      expect(find.text('(missing) its'), findsOneWidget);
      expect(find.byKey(const ValueKey('wfd-ordered')), findsOneWidget);
      expect(find.byKey(const ValueKey('wfd-assumption')), findsOneWidget);
      final mistakes = s.history.last(item.id)!.mistakes;
      expect(mistakes, contains('spelling "libary" → "library"'));
      expect(s.history.needsRetry(), contains(item.id));
    });

    testWidgets('fill in the blanks: spelling feedback per gap', (
      tester,
    ) async {
      useTallScreen(tester);
      final s = await services();
      final item = byType(TaskType.listeningFillInBlanks); // lfib-0001
      await tester.pumpWidget(wrap(PracticeScreen(item: item, services: s)));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('gap-0')), 'atention');
      await tester.enterText(find.byKey(const ValueKey('gap-1')), 'reduces');
      await tester.tap(find.byKey(const ValueKey('check')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('spelling: you typed "atention"'),
        findsOneWidget,
      );
      expect(find.text('Gap 2: correct'), findsOneWidget);
      expect(find.textContaining('Gap 3: missing'), findsOneWidget);
    });

    testWidgets('highlight incorrect words: tap to toggle, scored with '
        'negative marking', (tester) async {
      useTallScreen(tester);
      final s = await services();
      final item = byType(TaskType.highlightIncorrectWords);
      final errors = (item.answerKey!['errors'] as List).cast<int>();
      await tester.pumpWidget(wrap(PracticeScreen(item: item, services: s)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('word-${errors.first}')));
      await tester.tap(find.byKey(const ValueKey('word-0'))); // a correct word
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('check')));
      await tester.pumpAndSettle();
      expect(find.text('Score: 0 / ${errors.length}'), findsOneWidget);
      expect(find.byKey(ValueKey('hiw-fix-${errors.first}')), findsOneWidget);
    });
  });

  test('dictation feedback alignment', () {
    final fb = dictationFeedback(
      'Rising interest rates usually reduce demand.',
      'rising intrest rates reduce demand demand',
    );
    expect(
      [for (final w in fb.words) w.status],
      [
        WordStatus.correct,
        WordStatus.misspelled,
        WordStatus.correct,
        WordStatus.missing,
        WordStatus.correct,
        WordStatus.correct,
      ],
    );
    expect(fb.extra, ['demand']);
  });
}

const practiceTypes = [
  TaskType.summarizeSpokenText,
  TaskType.listeningMultipleChoiceMultiple,
  TaskType.listeningFillInBlanks,
  TaskType.highlightCorrectSummary,
  TaskType.listeningMultipleChoiceSingle,
  TaskType.selectMissingWord,
  TaskType.highlightIncorrectWords,
  TaskType.writeFromDictation,
];
