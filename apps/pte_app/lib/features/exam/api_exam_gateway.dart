import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:pte_core/pte_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../content/api_content_repository.dart';
import '../../content/item.dart';
import '../../net/authorized_send.dart';
import 'exam_gateway.dart';

/// Exam Mode with the server as the authority for order and time.
///
/// Network-retry safety: the idempotency key for an answer is derived from
/// (attempt, seq), so resending the same answer after a timeout can't create
/// a second response.
class ApiExamGateway implements ExamGateway {
  ApiExamGateway({
    required this.baseUrl,
    required this.token,
    required this.prefs,
    required this.clock,
    http.Client? client,
  }) : _http = client ?? http.Client();

  final Uri baseUrl;
  final TokenProvider token;
  final SharedPreferences prefs;
  final DateTime Function() clock;
  final http.Client _http;

  static const _lastKey = 'exam.remote_last_submitted';

  Future<Object?> _call(
    String method,
    String path, {
    Object? body,
    Map<String, String> extra = const {},
  }) async {
    final res = await sendAuthorized(
      _http,
      method,
      baseUrl.resolve(path),
      token: await token(),
      headers: {'Content-Type': 'application/json', ...extra},
      body: body == null ? null : jsonEncode(body),
    );
    if (res.statusCode == 409) {
      throw ExamRejected(_detail(res));
    }
    if (res.statusCode >= 300) {
      throw ApiException(res.statusCode, _detail(res));
    }
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  String _detail(http.Response r) => apiDetail(r);

  ExamView _view(Map<String, dynamic> j) {
    final cur = j['current'] as Map<String, dynamic>?;
    final submitted = j['status'] != 'in_progress';
    if (submitted) prefs.setString(_lastKey, j['id'] as String);
    return ExamView(
      attemptId: j['id'] as String,
      submitted: submitted,
      totalItems: j['total_items'] as int,
      currentSeq: cur?['seq'] as int?,
      currentItem: cur == null
          ? null
          : Item(
              id: '${j['id']}-${cur['seq']}',
              type: TaskType.values.byName(cur['task_type'] as String),
              version: 1,
              topic: '',
              content: (cur['content'] as Map).cast<String, Object?>(),
            ),
      // `remaining_seconds` (time until the item closes) is new in Phase 1.5;
      // older servers only send the section value.
      sectionRemaining: Duration(
        seconds:
            (j['remaining_seconds'] ?? j['section_remaining_seconds']) as int,
      ),
      itemRemaining: j['item_remaining_seconds'] == null
          ? null
          : Duration(seconds: j['item_remaining_seconds'] as int),
      observedAt: clock(),
    );
  }

  @override
  Future<ExamView?> active() async {
    final j = await _call('GET', '/v1/exam-attempts/active');
    return j == null ? null : _view(j as Map<String, dynamic>);
  }

  @override
  Future<String?> lastSubmittedAttemptId() async => prefs.getString(_lastKey);

  @override
  Future<ExamView> start() async {
    final forms = (await _call('GET', '/v1/exam-attempts/forms') as List)
        .cast<Map<String, dynamic>>();
    if (forms.isEmpty) throw ExamRejected('No mock test is available yet.');
    final j = await _call(
      'POST',
      // Newest form (forms are listed oldest first).
      '/v1/exam-attempts?test_form_id=${forms.last['id']}',
    );
    return _view(j as Map<String, dynamic>);
  }

  @override
  Future<ExamView> refresh(String attemptId) async => _view(
    await _call('GET', '/v1/exam-attempts/$attemptId') as Map<String, dynamic>,
  );

  @override
  Future<ExamView> submit(
    String attemptId,
    int seq,
    Map<String, Object?> r,
  ) async => _view(
    await _call(
          'POST',
          '/v1/exam-attempts/$attemptId/responses',
          body: {'seq': seq, 'response': r},
          extra: {'Idempotency-Key': '$attemptId-$seq'},
        )
        as Map<String, dynamic>,
  );

  @override
  Future<ExamView> finish(String attemptId) async => _view(
    await _call('POST', '/v1/exam-attempts/$attemptId/finish')
        as Map<String, dynamic>,
  );

  @override
  Future<ExamReport> report(String attemptId) async {
    // D-19 (Review 2): finalisation is an explicit, idempotent write; the
    // report itself is a read-only GET.
    await _call('POST', '/v1/exam-attempts/$attemptId/finalize');
    final j =
        await _call('GET', '/v1/exam-attempts/$attemptId/report')
            as Map<String, dynamic>;
    final rows = <ReportRow>[
      for (final r in (j['items'] as List).cast<Map<String, dynamic>>())
        ReportRow(
          seq: r['seq'] as int,
          type: TaskType.values.byName(r['task_type'] as String),
          answered: r['answered'] as bool,
          points: r['points'] as int,
          maxPoints: r['max_points'] as int?,
          incomplete: r['incomplete'] as bool,
          needsAiScoring: r['scoring_status'] == 'needs_ai_scoring',
          audioInterrupted: r['audio_interrupted'] == true,
          item: Item(
            id: '$attemptId-${r['seq']}',
            type: TaskType.values.byName(r['task_type'] as String),
            version: 1,
            topic: '',
            content: const {},
            explanation: (r['explanation'] as Map?)?.cast<String, Object?>(),
          ),
        ),
    ];
    return ExamReport(rows, j['notice'] as String);
  }

  @override
  Future<void> discard(String attemptId) async {
    // Server attempts are kept: they are the audit record. Only the local
    // pointer to the last report is cleared.
    await prefs.remove(_lastKey);
  }
}
