import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// One checked practice attempt (stored on the device).
class PracticeAttempt {
  const PracticeAttempt({
    required this.at,
    required this.points,
    required this.maxPoints,
    this.mistakes = const [],
  });

  final DateTime at;
  final int points;
  final int maxPoints;

  /// Short labels of what went wrong, e.g. `missing: "carbon"`,
  /// `spelling: "atention" → "attention"`, `option C`.
  final List<String> mistakes;

  bool get fullMarks => points >= maxPoints;

  Map<String, Object?> toJson() => {
    'at': at.toUtc().toIso8601String(),
    'p': points,
    'm': maxPoints,
    if (mistakes.isNotEmpty) 'x': mistakes,
  };

  factory PracticeAttempt.fromJson(Map<String, Object?> j) => PracticeAttempt(
    at: DateTime.parse(j['at'] as String),
    points: j['p'] as int,
    maxPoints: j['m'] as int,
    mistakes: ((j['x'] as List?) ?? const []).cast<String>(),
  );
}

/// Practice performance history and mistake tracking (FT2-C). Kept on the
/// device only; at most [maxPerItem] attempts per item.
class PracticeHistory {
  PracticeHistory(this._prefs);

  /// In-memory history (tests, or builds without storage).
  PracticeHistory.memory() : _prefs = null;

  static const _key = 'practice.history.v1';
  static const maxPerItem = 20;
  final SharedPreferences? _prefs;
  Map<String, List<PracticeAttempt>>? _cache;

  Map<String, List<PracticeAttempt>> get _all {
    if (_cache != null) return _cache!;
    final raw = _prefs?.getString(_key);
    final out = <String, List<PracticeAttempt>>{};
    if (raw != null) {
      try {
        for (final e in (jsonDecode(raw) as Map).entries) {
          out[e.key as String] = [
            for (final a in e.value as List)
              PracticeAttempt.fromJson((a as Map).cast<String, Object?>()),
          ];
        }
      } on Object {
        // Corrupt history is discarded rather than crashing practice.
      }
    }
    return _cache = out;
  }

  List<PracticeAttempt> attempts(String itemId) =>
      List.unmodifiable(_all[itemId] ?? const []);

  PracticeAttempt? last(String itemId) {
    final a = _all[itemId];
    return a == null || a.isEmpty ? null : a.last;
  }

  /// Items whose most recent attempt did not get full marks.
  Set<String> needsRetry() => {
    for (final e in _all.entries)
      if (e.value.isNotEmpty && !e.value.last.fullMarks) e.key,
  };

  Future<void> record(String itemId, PracticeAttempt a) async {
    final list = [...(_all[itemId] ?? const <PracticeAttempt>[]), a];
    _all[itemId] = list.length > maxPerItem
        ? list.sublist(list.length - maxPerItem)
        : list;
    await _prefs?.setString(
      _key,
      jsonEncode({
        for (final e in _all.entries)
          e.key: [for (final x in e.value) x.toJson()],
      }),
    );
  }
}
