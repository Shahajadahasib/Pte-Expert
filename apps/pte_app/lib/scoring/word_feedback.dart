import 'package:pte_core/pte_core.dart';

/// Word-level feedback for dictation and typed gaps (FT2-C). Explanatory
/// only: scores come from pte_core.

enum WordStatus { correct, misspelled, missing }

class WordCheck {
  const WordCheck(this.expected, this.status, {this.typed});
  final String expected;
  final WordStatus status;
  final String? typed;
}

class DictationFeedback {
  const DictationFeedback(this.words, this.extra);

  /// One entry per reference word, in order.
  final List<WordCheck> words;

  /// Typed words that match nothing in the reference.
  final List<String> extra;

  int get missing => words.where((w) => w.status == WordStatus.missing).length;
  int get misspelled =>
      words.where((w) => w.status == WordStatus.misspelled).length;
}

/// Aligns the typed words with the reference in order (longest common
/// subsequence), then pairs leftover words between matches as spelling
/// mistakes when they are close (edit distance ≤ 2, or ≤ 1 for short words).
DictationFeedback dictationFeedback(String reference, String typed) {
  final ref = words(reference);
  final got = words(typed);
  final r = ref.map(normaliseToken).toList();
  final g = got.map(normaliseToken).toList();
  final n = r.length, m = g.length;
  final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      dp[i][j] = r[i] == g[j]
          ? dp[i + 1][j + 1] + 1
          : (dp[i + 1][j] >= dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1]);
    }
  }
  final out = <WordCheck>[];
  final extra = <String>[];
  var i = 0, j = 0;
  final pendingRef = <int>[], pendingGot = <int>[];

  void flush() {
    // Pair leftover words in the gap as spelling mistakes where plausible.
    final usedGot = <int>{};
    for (final ri in pendingRef) {
      int? best;
      for (final gj in pendingGot) {
        if (usedGot.contains(gj)) continue;
        if (isCloseSpelling(r[ri], g[gj])) {
          best = gj;
          break;
        }
      }
      if (best != null) {
        usedGot.add(best);
        out.add(WordCheck(ref[ri], WordStatus.misspelled, typed: got[best]));
      } else {
        out.add(WordCheck(ref[ri], WordStatus.missing));
      }
    }
    for (final gj in pendingGot) {
      if (!usedGot.contains(gj)) extra.add(got[gj]);
    }
    pendingRef.clear();
    pendingGot.clear();
  }

  while (i < n || j < m) {
    if (i < n && j < m && r[i] == g[j]) {
      flush();
      out.add(WordCheck(ref[i], WordStatus.correct, typed: got[j]));
      i++;
      j++;
    } else if (j < m && (i == n || dp[i][j + 1] >= dp[i + 1][j])) {
      pendingGot.add(j++);
    } else {
      pendingRef.add(i++);
    }
  }
  flush();
  return DictationFeedback(out, extra);
}

/// True when [typed] looks like a misspelling of [expected].
bool isCloseSpelling(String expected, String typed) {
  final a = normaliseToken(expected), b = normaliseToken(typed);
  if (a == b || a.isEmpty || b.isEmpty) return false;
  final limit = a.length <= 4 ? 1 : 2;
  return editDistance(a, b) <= limit;
}

int editDistance(String a, String b) {
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      final del = prev[j] + 1, ins = cur[j - 1] + 1, sub = prev[j - 1] + cost;
      cur[j] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
    }
    prev = cur;
  }
  return prev[b.length];
}
