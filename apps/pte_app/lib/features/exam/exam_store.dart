import 'dart:convert';

import 'package:pte_core/pte_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local persistence of the active exam attempt so that it can be resumed
/// after an app kill, crash or network loss.
///
/// Phase 2 adds the server as the authority. This local copy then becomes a
/// write-ahead cache that is reconciled with `GET /v1/exam-attempts/{id}`.
class ExamStore {
  ExamStore(this._prefs);
  final SharedPreferences _prefs;

  static const _sessionKey = 'exam.active_session';
  static const _draftKey = 'exam.current_draft';

  Future<void> save(ExamSession s) =>
      _prefs.setString(_sessionKey, jsonEncode(s.toJson()));

  ExamSession? load() {
    final raw = _prefs.getString(_sessionKey);
    if (raw == null) return null;
    try {
      return ExamSession.fromJson(
        (jsonDecode(raw) as Map).cast<String, Object?>(),
      );
    } on Object {
      // A corrupt save must not brick the app. Discard it. (A real attempt
      // can still be recovered from the server copy.)
      return null;
    }
  }

  /// Unsubmitted answer for the current item (e.g. half-typed summary).
  Future<void> saveDraft(int seq, Map<String, Object?> response) => _prefs
      .setString(_draftKey, jsonEncode({'seq': seq, 'response': response}));

  Map<String, Object?>? loadDraft(int seq) {
    final raw = _prefs.getString(_draftKey);
    if (raw == null) return null;
    final j = jsonDecode(raw) as Map;
    if (j['seq'] != seq) return null;
    return (j['response'] as Map).cast<String, Object?>();
  }

  Future<void> clearDraft() => _prefs.remove(_draftKey);

  Future<void> clear() async {
    await _prefs.remove(_sessionKey);
    await _prefs.remove(_draftKey);
  }
}
