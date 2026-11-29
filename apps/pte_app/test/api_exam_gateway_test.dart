import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pte_app/features/exam/api_exam_gateway.dart';
import 'package:pte_app/features/exam/exam_gateway.dart';
import 'package:pte_core/pte_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, Object?> attempt({
  String status = 'in_progress',
  int? seq = 0,
  int remaining = 600,
}) => {
  'id': 'att-1',
  'status': status,
  'total_items': 2,
  'current': seq == null
      ? null
      : {
          'seq': seq,
          'task_type': 'summarizeWrittenText',
          'section': 'speakingWriting',
          'content': {'passage': 'p'},
        },
  'section_remaining_seconds': remaining,
  'server_time': '2026-01-01T09:00:00Z',
};

void main() {
  late List<http.Request> calls;
  late DateTime now;

  Future<ApiExamGateway> gateway(
    http.Response Function(http.Request) handler,
  ) async {
    SharedPreferences.setMockInitialValues({});
    calls = [];
    now = DateTime.utc(2026, 1, 1, 9);
    return ApiExamGateway(
      baseUrl: Uri.parse('http://api.test'),
      token: () async => 'tok',
      prefs: await SharedPreferences.getInstance(),
      clock: () => now,
      client: MockClient((req) async {
        calls.add(req);
        return handler(req);
      }),
    );
  }

  http.Response json(Object? body, [int code = 200]) =>
      http.Response(jsonEncode(body), code);

  test('start picks the first form and maps the exam-safe item', () async {
    final gw = await gateway(
      (r) => r.url.path.endsWith('/forms')
          ? json([
              {'id': 'form-1', 'name': 'mini', 'total_items': 2},
            ])
          : json(attempt(), 201),
    );
    final v = await gw.start();
    expect(calls.last.url.query, 'test_form_id=form-1');
    expect(calls.last.headers['Authorization'], 'Bearer tok');
    expect(v.currentItem!.type, TaskType.summarizeWrittenText);
    expect(v.currentItem!.answerKey, isNull);
    expect(v.sectionRemaining, const Duration(minutes: 10));
  });

  test('local countdown between server calls', () async {
    final gw = await gateway((_) => json(attempt(remaining: 90)));
    final v = await gw.refresh('att-1');
    now = now.add(const Duration(seconds: 30));
    expect(v.remainingAt(now), const Duration(seconds: 60));
    now = now.add(const Duration(minutes: 5));
    expect(v.remainingAt(now), Duration.zero);
  });

  test('answers carry a deterministic idempotency key', () async {
    final gw = await gateway((_) => json(attempt(seq: 1)));
    await gw.submit('att-1', 0, {'text': 'x'});
    await gw.submit('att-1', 0, {'text': 'x'}); // network retry
    expect(calls.map((c) => c.headers['Idempotency-Key']).toSet(), {'att-1-0'});
    expect(jsonDecode(calls.first.body), {
      'seq': 0,
      'response': {'text': 'x'},
    });
  });

  test('409 from server becomes ExamRejected', () async {
    final gw = await gateway(
      (_) => json({'detail': 'expected seq 1, got 0'}, 409),
    );
    expect(
      gw.submit('att-1', 0, {}),
      throwsA(
        isA<ExamRejected>().having(
          (e) => e.message,
          'message',
          contains('seq'),
        ),
      ),
    );
  });

  test('no active attempt -> null; submitted attempt remembered', () async {
    final gw = await gateway(
      (r) => r.url.path.endsWith('/active')
          ? json(null)
          : json(attempt(status: 'submitted', seq: null)),
    );
    expect(await gw.active(), isNull);
    expect(await gw.lastSubmittedAttemptId(), isNull);
    final v = await gw.finish('att-1');
    expect(v.submitted, isTrue);
    expect(await gw.lastSubmittedAttemptId(), 'att-1');
  });

  test('report maps rows and keeps the unofficial notice', () async {
    final gw = await gateway(
      (_) => json({
        'attempt_id': 'att-1',
        'status': 'scored',
        'estimate': null,
        'notice': 'unofficial',
        'items': [
          {
            'seq': 0,
            'task_type': 'summarizeWrittenText',
            'answered': true,
            'points': 1,
            'max_points': 1,
            'incomplete': true,
            'rules_version': 'form-1.0.0',
            'explanation': {'summary': 's'},
          },
          {
            'seq': 1,
            'task_type': 'reorderParagraphs',
            'answered': false,
            'points': 0,
            'max_points': null,
            'incomplete': false,
            'rules_version': null,
            'explanation': {},
          },
          {
            'seq': 2,
            'task_type': 'readAloud',
            'answered': true,
            'scoring_status': 'needs_ai_scoring',
            'points': 0,
            'max_points': null,
            'incomplete': false,
            'rules_version': null,
            'explanation': {},
          },
        ],
      }),
    );
    final r = await gw.report('att-1');
    expect(r.notice, 'unofficial');
    expect(r.unanswered, 1);
    expect(r.rows.first.incomplete, isTrue);
    expect(r.rows.first.item!.explanation!['summary'], 's');
    expect(r.rows.last.needsAiScoring, isTrue);
  });
}
