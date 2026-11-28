/// Text utilities shared by objective scoring and form validation.
///
/// Pearson does not publish its tokeniser. These rules are ours and are
/// versioned. Changing them changes scores, so bump [textRulesVersion].
const String textRulesVersion = 'text-1.0.0';

final RegExp _wordPattern = RegExp(r"[A-Za-z0-9]+(?:['’\-][A-Za-z0-9]+)*");

/// Words as a word counter would see them. Hyphenated and apostrophe
/// compounds count as one word ("well-known", "don't"). Numbers count as words.
List<String> words(String text) =>
    _wordPattern.allMatches(text).map((m) => m.group(0)!).toList();

int wordCount(String text) => words(text).length;

/// Case-folded token used for answer matching. Curly apostrophes are unified.
String normaliseToken(String token) =>
    token.trim().toLowerCase().replaceAll('’', "'");

List<String> normalisedWords(String text) =>
    words(text).map(normaliseToken).toList();

/// True when the text has letters and every letter is upper case. Pearson
/// gives Form 0 to text written in capital letters.
bool isAllCaps(String text) {
  final letters = text.replaceAll(RegExp(r'[^A-Za-z]'), '');
  if (letters.length < 2) return false;
  return letters == letters.toUpperCase();
}

bool hasPunctuation(String text) => RegExp(r'[.,;:!?]').hasMatch(text);

/// Lines that look like bullet points.
bool _isBulletLine(String line) =>
    RegExp(r'^\s*([-*•‣▪]|\d+[.)])\s+').hasMatch(line);

/// True when every non-empty line is a bullet.
bool isBulletsOnly(String text) {
  final lines =
      text.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty).toList();
  return lines.isNotEmpty && lines.every(_isBulletLine);
}

/// Splits into sentences on terminal punctuation (. ! ?) followed by
/// whitespace and a capital letter or digit, or by the end of the text.
/// Decimal numbers and common abbreviations are protected.
List<String> sentences(String text) {
  var t = text.trim();
  if (t.isEmpty) return const [];
  const abbreviations = [
    'e.g.', 'i.e.', 'etc.', 'Mr.', 'Mrs.', 'Ms.', 'Dr.', 'Prof.', 'vs.', //
    'U.S.', 'U.K.', 'a.m.', 'p.m.',
  ];
  for (final a in abbreviations) {
    t = t.replaceAll(a, a.replaceAll('.', '\u0000'));
  }
  final parts = t
      .split(RegExp(r'(?<=[.!?])\s+(?=[A-Z0-9"“(])'))
      .map((s) => s.replaceAll('\u0000', '.').trim())
      .where((s) => s.isNotEmpty)
      .toList();
  return parts;
}
