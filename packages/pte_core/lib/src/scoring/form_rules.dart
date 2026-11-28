import 'text.dart';

const String formRulesVersion = 'form-1.0.0';

/// Machine-readable reasons, so the UI can explain them in any language.
enum FormIssue {
  tooFewWords,
  tooManyWords,
  notOneSentence,
  allCapitals,
  noPunctuation,
  bulletsOnly,
  // Warnings (do not change the band; see notes below).
  missingTerminalPunctuation,
  veryShortSentences,
}

class FormResult {
  const FormResult({
    required this.band,
    required this.maxBand,
    required this.wordCount,
    this.issues = const [],
    this.warnings = const [],
  });

  final int band;
  final int maxBand;
  final int wordCount;

  /// Issues that set the band.
  final List<FormIssue> issues;

  /// [EXPERIMENTAL] signals we show to students but do not score, because
  /// Pearson's exact detection rule is not published.
  final List<FormIssue> warnings;

  /// Pearson: a Form score of 0 means the item earns no points at all.
  bool get gatesItemToZero => band == 0;
}

/// Summarize Written Text: [PUBLIC-RULE] Form 1 = one single complete sentence
/// of 5-75 words; Form 0 = not one single complete sentence, fewer than 5 or
/// more than 75 words, or written in capital letters.
FormResult summarizeWrittenTextForm(String text) {
  final n = wordCount(text);
  final issues = <FormIssue>[];
  final warnings = <FormIssue>[];
  if (n < 5) issues.add(FormIssue.tooFewWords);
  if (n > 75) issues.add(FormIssue.tooManyWords);
  if (sentences(text).length > 1) issues.add(FormIssue.notOneSentence);
  if (isAllCaps(text)) issues.add(FormIssue.allCapitals);
  if (n > 0 && !RegExp(r'[.!?]["”’)]?\s*$').hasMatch(text.trim())) {
    warnings.add(FormIssue.missingTerminalPunctuation);
  }
  return FormResult(
    band: issues.isEmpty ? 1 : 0,
    maxBand: 1,
    wordCount: n,
    issues: issues,
    warnings: warnings,
  );
}

/// Write Essay: [PUBLIC-RULE] 2 = 200-300 words; 1 = 120-199 or 301-380;
/// 0 = under 120 or over 380, capital letters, no punctuation, or only bullet
/// points or very short sentences.
FormResult writeEssayForm(String text) => _bandedForm(
      text,
      full: (200, 300),
      partial: (120, 380),
    );

/// Summarize Spoken Text: [PUBLIC-RULE] 2 = 50-70 words; 1 = 40-49 or 71-100;
/// 0 = under 40 or over 100, capital letters, no punctuation, or only bullet
/// points or very short sentences.
FormResult summarizeSpokenTextForm(String text) => _bandedForm(
      text,
      full: (50, 70),
      partial: (40, 100),
    );

FormResult _bandedForm(
  String text, {
  required (int, int) full,
  required (int, int) partial,
}) {
  final n = wordCount(text);
  final issues = <FormIssue>[];
  final warnings = <FormIssue>[];
  if (n < partial.$1) issues.add(FormIssue.tooFewWords);
  if (n > partial.$2) issues.add(FormIssue.tooManyWords);
  if (isAllCaps(text)) issues.add(FormIssue.allCapitals);
  if (n > 0 && !hasPunctuation(text)) issues.add(FormIssue.noPunctuation);
  if (n > 0 && isBulletsOnly(text)) issues.add(FormIssue.bulletsOnly);

  // "very short sentences": Pearson gives no threshold. We warn when the mean
  // sentence length is under 5 words. This is not scored.
  final ss = sentences(text);
  if (ss.length >= 3) {
    final mean = ss.map(wordCount).reduce((a, b) => a + b) / ss.length;
    if (mean < 5) warnings.add(FormIssue.veryShortSentences);
  }

  int band;
  if (issues.isNotEmpty) {
    band = 0;
  } else if (n >= full.$1 && n <= full.$2) {
    band = 2;
  } else {
    band = 1;
  }
  // Out-of-partial-range word counts are already issues, so a non-empty
  // [issues] list always means band 0.
  if (band == 1) {
    if (n < full.$1) warnings.add(FormIssue.tooFewWords);
    if (n > full.$2) warnings.add(FormIssue.tooManyWords);
  }
  return FormResult(
    band: band,
    maxBand: 2,
    wordCount: n,
    issues: issues,
    warnings: warnings,
  );
}

/// Spelling trait (Write Essay, Summarize Spoken Text):
/// [PUBLIC-RULE] 2 = correct spelling; 1 = one spelling error; 0 = more than one.
int spellingBand(int spellingErrors) {
  if (spellingErrors < 0) throw ArgumentError.value(spellingErrors);
  if (spellingErrors == 0) return 2;
  if (spellingErrors == 1) return 1;
  return 0;
}
