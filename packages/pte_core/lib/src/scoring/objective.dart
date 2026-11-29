import 'text.dart';

/// Version of the objective rule set. Stored with every score.
/// 1.1.0: added the order-sensitive Write from Dictation variant (D-08).
const String objectiveRulesVersion = 'objective-1.1.0';

/// Shown next to Write from Dictation results (decision D-08).
const String wfdAssumptionNote =
    'Pearson awards one point per correct word spelled correctly but does not '
    'publish how word order is matched. We show two results: "words correct" '
    '(order ignored) and "words in order" (longest in-order match). Neither is '
    "claimed to reproduce Pearson's scoring.";

/// Result of scoring one objective item.
class ObjectiveScore {
  const ObjectiveScore({
    required this.points,
    required this.maxPoints,
    this.correctUnits = const [],
    this.incorrectUnits = const [],
    this.missedUnits = const [],
  });

  /// Awarded points, never below zero.
  final int points;
  final int maxPoints;

  /// Indices/identifiers of units judged correct, incorrect (penalised or wrong),
  /// and missed (in the key but not given). Used for feedback in Teacher Mode.
  final List<Object> correctUnits;
  final List<Object> incorrectUnits;
  final List<Object> missedUnits;

  @override
  String toString() => 'ObjectiveScore($points/$maxPoints)';
}

int _floorZero(int v) => v < 0 ? 0 : v;

/// Multiple Choice Single Answer (Reading & Listening), Highlight Correct
/// Summary, Select Missing Word. [PUBLIC-RULE] 1 if correct, otherwise 0.
ObjectiveScore scoreSingleAnswer({
  required String? selected,
  required String correct,
}) {
  final ok = selected != null && selected == correct;
  return ObjectiveScore(
    points: ok ? 1 : 0,
    maxPoints: 1,
    correctUnits: ok ? [correct] : const [],
    incorrectUnits: (!ok && selected != null) ? [selected] : const [],
    missedUnits: ok ? const [] : [correct],
  );
}

/// Multiple Choice Multiple Answers (Reading & Listening).
/// [PUBLIC-RULE] +1 per correct option chosen, -1 per incorrect option chosen,
/// minimum 0.
ObjectiveScore scoreMultipleAnswers({
  required Set<String> selected,
  required Set<String> correct,
}) {
  if (correct.isEmpty) {
    throw ArgumentError.value(correct, 'correct', 'must not be empty');
  }
  final hits = selected.intersection(correct);
  final wrong = selected.difference(correct);
  return ObjectiveScore(
    points: _floorZero(hits.length - wrong.length),
    maxPoints: correct.length,
    correctUnits: hits.toList(),
    incorrectUnits: wrong.toList(),
    missedUnits: correct.difference(selected).toList(),
  );
}

/// Reading & Writing FIB (dropdown) and Reading FIB (drag & drop).
/// [PUBLIC-RULE] +1 per correctly completed blank; no deduction.
///
/// [responses] has one entry per blank (null = left empty).
/// [keys] has one entry per blank, listing accepted options. Usually there
/// is exactly one accepted option per blank.
ObjectiveScore scoreChoiceBlanks({
  required List<String?> responses,
  required List<Set<String>> keys,
}) {
  _checkSameLength(responses.length, keys.length);
  final correct = <int>[], incorrect = <int>[], missed = <int>[];
  for (var i = 0; i < keys.length; i++) {
    final r = responses[i];
    if (r != null && keys[i].contains(r)) {
      correct.add(i);
    } else {
      missed.add(i);
      if (r != null) incorrect.add(i);
    }
  }
  return ObjectiveScore(
    points: correct.length,
    maxPoints: keys.length,
    correctUnits: correct,
    incorrectUnits: incorrect,
    missedUnits: missed,
  );
}

/// Listening Fill in the Blanks (type in).
/// [PUBLIC-RULE] +1 per blank with the correct word spelled correctly.
/// Matching ignores case and surrounding whitespace. Spelling must be exact.
/// Variants such as British/American spellings count only if the item key
/// lists them.
ObjectiveScore scoreTypedBlanks({
  required List<String?> responses,
  required List<Set<String>> keys,
}) {
  _checkSameLength(responses.length, keys.length);
  final correct = <int>[], incorrect = <int>[], missed = <int>[];
  for (var i = 0; i < keys.length; i++) {
    final r = responses[i];
    final accepted = keys[i].map(normaliseToken).toSet();
    if (r != null && accepted.contains(normaliseToken(r))) {
      correct.add(i);
    } else {
      missed.add(i);
      if (r != null && r.trim().isNotEmpty) incorrect.add(i);
    }
  }
  return ObjectiveScore(
    points: correct.length,
    maxPoints: keys.length,
    correctUnits: correct,
    incorrectUnits: incorrect,
    missedUnits: missed,
  );
}

/// Re-order Paragraphs.
/// [PUBLIC-RULE] +1 for each pair of correct adjacent textboxes.
///
/// A response pair (a, b) earns a point when b directly follows a in the key.
/// The maximum is `key.length - 1`. The response may be partial (the student
/// moved only some boxes). Only the boxes placed are evaluated.
ObjectiveScore scoreReorder({
  required List<String> response,
  required List<String> key,
}) {
  if (key.length < 2) {
    throw ArgumentError.value(key, 'key', 'needs at least 2 paragraphs');
  }
  if (key.toSet().length != key.length) {
    throw ArgumentError.value(key, 'key', 'paragraph ids must be unique');
  }
  final keyPairs = <String>{
    for (var i = 0; i < key.length - 1; i++) '${key[i]}\u0001${key[i + 1]}',
  };
  final correct = <String>[], incorrect = <String>[];
  final given = <String>{};
  for (var i = 0; i < response.length - 1; i++) {
    final p = '${response[i]}\u0001${response[i + 1]}';
    final label = '${response[i]}>${response[i + 1]}';
    given.add(p);
    (keyPairs.contains(p) ? correct : incorrect).add(label);
  }
  return ObjectiveScore(
    points: correct.length,
    maxPoints: key.length - 1,
    correctUnits: correct,
    incorrectUnits: incorrect,
    missedUnits: keyPairs
        .difference(given)
        .map((p) => p.replaceAll('\u0001', '>'))
        .toList(),
  );
}

/// Highlight Incorrect Words.
/// [PUBLIC-RULE] +1 per correctly highlighted word, -1 per highlighted word
/// that is not an error, minimum 0.
///
/// Words are identified by their index in the displayed transcript.
ObjectiveScore scoreHighlightIncorrectWords({
  required Set<int> highlighted,
  required Set<int> errorIndices,
}) {
  if (errorIndices.isEmpty) {
    throw ArgumentError.value(
        errorIndices, 'errorIndices', 'must not be empty');
  }
  final hits = highlighted.intersection(errorIndices);
  final wrong = highlighted.difference(errorIndices);
  return ObjectiveScore(
    points: _floorZero(hits.length - wrong.length),
    maxPoints: errorIndices.length,
    correctUnits: hits.toList()..sort(),
    incorrectUnits: wrong.toList()..sort(),
    missedUnits: errorIndices.difference(highlighted).toList()..sort(),
  );
}

/// Write from Dictation.
/// [PUBLIC-RULE] +1 per correct word spelled correctly, 0 for each incorrect
/// or misspelled word; no deduction for extra words.
///
/// [EXPERIMENTAL] matching algorithm (Pearson does not publish one): the
/// reference and response are tokenised and case-folded. Each reference word
/// can be credited at most as many times as it occurs (multiset matching).
/// Word order is not required. [acceptedVariants] maps a reference word to
/// extra accepted spellings, e.g. {'colour': {'color'}}.
ObjectiveScore scoreWriteFromDictation({
  required String response,
  required String reference,
  Map<String, Set<String>> acceptedVariants = const {},
}) {
  final ref = normalisedWords(reference);
  if (ref.isEmpty) {
    throw ArgumentError.value(reference, 'reference', 'must contain words');
  }
  final pool = <String, int>{};
  for (final w in normalisedWords(response)) {
    pool[w] = (pool[w] ?? 0) + 1;
  }
  final variants = {
    for (final e in acceptedVariants.entries)
      normaliseToken(e.key): e.value.map(normaliseToken).toSet(),
  };
  final correct = <int>[], missed = <int>[];
  for (var i = 0; i < ref.length; i++) {
    final candidates = {ref[i], ...?variants[ref[i]]};
    final match = candidates.firstWhere(
      (c) => (pool[c] ?? 0) > 0,
      orElse: () => '',
    );
    if (match.isNotEmpty) {
      pool[match] = pool[match]! - 1;
      correct.add(i);
    } else {
      missed.add(i);
    }
  }
  final extras = <String>[
    for (final e in pool.entries)
      for (var k = 0; k < e.value; k++) e.key,
  ];
  return ObjectiveScore(
    points: correct.length,
    maxPoints: ref.length,
    correctUnits: correct,
    incorrectUnits: extras,
    missedUnits: missed,
  );
}

/// Write from Dictation, **order-sensitive** variant (decision D-08):
/// points = length of the longest common subsequence of reference words and
/// response words (case-insensitive, punctuation ignored, listed spelling
/// variants accepted). [ASSUMPTION S1] This is one of two reported results;
/// see [wfdAssumptionNote].
ObjectiveScore scoreWriteFromDictationOrdered({
  required String response,
  required String reference,
  Map<String, Set<String>> acceptedVariants = const {},
}) {
  final ref = normalisedWords(reference);
  if (ref.isEmpty) {
    throw ArgumentError.value(reference, 'reference', 'must contain words');
  }
  final res = normalisedWords(response);
  final variants = {
    for (final e in acceptedVariants.entries)
      normaliseToken(e.key): e.value.map(normaliseToken).toSet(),
  };
  bool same(String r, String w) =>
      r == w || (variants[r]?.contains(w) ?? false);
  // dp[i][j] = LCS of ref[i..] and res[j..]
  final dp =
      List.generate(ref.length + 1, (_) => List<int>.filled(res.length + 1, 0));
  for (var i = ref.length - 1; i >= 0; i--) {
    for (var j = res.length - 1; j >= 0; j--) {
      dp[i][j] = same(ref[i], res[j])
          ? dp[i + 1][j + 1] + 1
          : (dp[i + 1][j] > dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1]);
    }
  }
  final matched = <int>[];
  var i = 0, j = 0;
  while (i < ref.length && j < res.length) {
    if (same(ref[i], res[j])) {
      matched.add(i);
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      i++;
    } else {
      j++;
    }
  }
  return ObjectiveScore(
    points: matched.length,
    maxPoints: ref.length,
    correctUnits: matched,
    missedUnits: [
      for (var x = 0; x < ref.length; x++)
        if (!matched.contains(x)) x,
    ],
  );
}

/// Answer Short Question, scored on the ASR transcript.
/// [PUBLIC-RULE] 1 = appropriate word choice, 0 = inappropriate.
///
/// [EXPERIMENTAL] policy: correct when any accepted answer appears as a
/// contiguous word sequence in the transcript, and no listed *distractor*
/// answer also appears (hedging between answers is incorrect).
ObjectiveScore scoreAnswerShortQuestion({
  required String transcript,
  required List<String> acceptedAnswers,
  List<String> distractors = const [],
}) {
  final t = normalisedWords(transcript);
  bool containsPhrase(String phrase) {
    final p = normalisedWords(phrase);
    if (p.isEmpty || p.length > t.length) return false;
    for (var i = 0; i + p.length <= t.length; i++) {
      var ok = true;
      for (var j = 0; j < p.length; j++) {
        if (t[i + j] != p[j]) {
          ok = false;
          break;
        }
      }
      if (ok) return true;
    }
    return false;
  }

  final hit = acceptedAnswers.where(containsPhrase).toList();
  final hedged = distractors.where(containsPhrase).toList();
  final ok = hit.isNotEmpty && hedged.isEmpty;
  return ObjectiveScore(
    points: ok ? 1 : 0,
    maxPoints: 1,
    correctUnits: hit,
    incorrectUnits: hedged,
  );
}

void _checkSameLength(int a, int b) {
  if (a != b) {
    throw ArgumentError('responses ($a) and keys ($b) differ in length');
  }
}
