import 'text.dart';

const String speechContentRulesVersion = 'speech-content-1.0.0';

/// Filled-pause tokens ignored in content scoring. Pearson: "Hesitations,
/// filled or unfilled pauses, leading or trailing material are ignored in the
/// scoring of content" (Repeat Sentence). [EXPERIMENTAL] list.
const Set<String> fillerTokens = {
  'um',
  'uh',
  'erm',
  'er',
  'ah',
  'eh',
  'hmm',
  'mm',
  'uhm',
  'umm',
};

enum AlignOp { match, substitution, omission, insertion }

class AlignedWord {
  const AlignedWord(this.op, {this.reference, this.spoken, this.refIndex});
  final AlignOp op;
  final String? reference;
  final String? spoken;
  final int? refIndex;
  @override
  String toString() => '${op.name}(${reference ?? '-'}|${spoken ?? '-'})';
}

class WordAlignment {
  const WordAlignment(this.words);
  final List<AlignedWord> words;

  int count(AlignOp op) => words.where((w) => w.op == op).length;
  int get substitutions => count(AlignOp.substitution);
  int get omissions => count(AlignOp.omission);
  int get insertions => count(AlignOp.insertion);
  int get matches => count(AlignOp.match);

  /// Pearson (Read Aloud): "Each replacement, omission or insertion of a word
  /// counts as one error."
  int get errors => substitutions + omissions + insertions;
}

List<String> _clean(String text) =>
    normalisedWords(text).where((w) => !fillerTokens.contains(w)).toList();

/// Word-level Levenshtein alignment of [spoken] against [reference].
/// Ties prefer match, then substitution, then omission, then insertion.
WordAlignment alignWords({required String reference, required String spoken}) {
  final r = _clean(reference);
  final s = _clean(spoken);
  final n = r.length, m = s.length;
  final d = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = 0; i <= n; i++) {
    d[i][0] = i;
  }
  for (var j = 0; j <= m; j++) {
    d[0][j] = j;
  }
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      final cost = r[i - 1] == s[j - 1] ? 0 : 1;
      var best = d[i - 1][j - 1] + cost;
      if (d[i - 1][j] + 1 < best) best = d[i - 1][j] + 1;
      if (d[i][j - 1] + 1 < best) best = d[i][j - 1] + 1;
      d[i][j] = best;
    }
  }
  final out = <AlignedWord>[];
  var i = n, j = m;
  while (i > 0 || j > 0) {
    if (i > 0 && j > 0) {
      final cost = r[i - 1] == s[j - 1] ? 0 : 1;
      if (d[i][j] == d[i - 1][j - 1] + cost) {
        out.add(AlignedWord(
          cost == 0 ? AlignOp.match : AlignOp.substitution,
          reference: r[i - 1],
          spoken: s[j - 1],
          refIndex: i - 1,
        ));
        i--;
        j--;
        continue;
      }
    }
    if (i > 0 && d[i][j] == d[i - 1][j] + 1) {
      out.add(
          AlignedWord(AlignOp.omission, reference: r[i - 1], refIndex: i - 1));
      i--;
    } else {
      out.add(AlignedWord(AlignOp.insertion, spoken: s[j - 1]));
      j--;
    }
  }
  return WordAlignment(out.reversed.toList());
}

/// Length of the longest common subsequence of reference words found in the
/// response, i.e. "words from the prompt in the correct sequence".
int wordsInSequence({required String reference, required String spoken}) {
  final r = _clean(reference);
  final s = _clean(spoken);
  final prev = List<int>.filled(s.length + 1, 0);
  for (var i = 1; i <= r.length; i++) {
    var diag = 0;
    for (var j = 1; j <= s.length; j++) {
      final tmp = prev[j];
      prev[j] = r[i - 1] == s[j - 1]
          ? diag + 1
          : (prev[j] > prev[j - 1] ? prev[j] : prev[j - 1]);
      diag = tmp;
    }
  }
  return prev[s.length];
}

/// Repeat Sentence Content band, from the Score Guide descriptors:
/// 3 = all words in the correct sequence; 2 = at least 50 %; 1 = less than
/// 50 %; 0 = almost nothing from the prompt.
///
/// [EXPERIMENTAL] the guide does not define "almost nothing". We use fewer
/// than 2 words in sequence, or under 15 % of the prompt.
/// Insertions do not lower the band. The guide's band text refers only to
/// prompt words reproduced.
int repeatSentenceContentBand({
  required String reference,
  required String spoken,
}) {
  final total = _clean(reference).length;
  if (total == 0) throw ArgumentError.value(reference, 'reference');
  final inSeq = wordsInSequence(reference: reference, spoken: spoken);
  final ratio = inSeq / total;
  if (inSeq == total) return 3;
  if (ratio >= 0.5) return 2;
  if (inSeq < 2 || ratio < 0.15) return 0;
  return 1;
}
