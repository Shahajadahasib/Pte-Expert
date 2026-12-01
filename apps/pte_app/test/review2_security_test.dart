// Review 2, D-17a: credentials must not leak through redirects or errors.
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pte_app/content/api_content_repository.dart';
import 'package:pte_app/features/exam/api_exam_gateway.dart';
import 'package:pte_app/net/authorized_send.dart';
import 'package:shared_preferences/shared_preferences.dart';

const secret = 'header.payload.signature-SECRET';

void main() {
  test('requests are sent with followRedirects disabled', () async {
    http.BaseRequest? seen;
    final client = MockClient((req) async {
      seen = req;
      return http.Response('[]', 200);
    });
    await ApiContentRepository(
      baseUrl: Uri.parse('https://api.example.test'),
      token: () async => secret,
      client: client,
    ).allItems();
    expect(seen!.followRedirects, isFalse);
    expect(seen!.headers['Authorization'], 'Bearer $secret');
  });

  test(
    'a redirect is refused and the message has no token or target',
    () async {
      final client = MockClient(
        (_) async => http.Response(
          '',
          307,
          headers: {'location': 'http://evil.example/steal'},
        ),
      );
      final repo = ApiContentRepository(
        baseUrl: Uri.parse('https://api.example.test'),
        token: () async => secret,
        client: client,
      );
      Object? error;
      try {
        await repo.allItems();
      } on Object catch (e) {
        error = e;
      }
      expect(error, isA<RedirectRefused>());
      expect('$error', isNot(contains(secret)));
      expect('$error', isNot(contains('evil.example')));
    },
  );

  test('exam gateway refuses redirects too', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final client = MockClient((req) async {
      expect(req.followRedirects, isFalse);
      return http.Response('', 302, headers: {'location': 'https://x.test'});
    });
    final gw = ApiExamGateway(
      baseUrl: Uri.parse('https://api.example.test'),
      token: () async => secret,
      prefs: prefs,
      clock: DateTime.now,
      client: client,
    );
    await expectLater(gw.refresh('a1'), throwsA(isA<RedirectRefused>()));
  });

  test(
    'long error bodies are truncated and token-free in ApiException',
    () async {
      final client = MockClient((_) async => http.Response('x' * 5000, 500));
      final repo = ApiContentRepository(
        baseUrl: Uri.parse('https://api.example.test'),
        token: () async => secret,
        client: client,
      );
      try {
        await repo.allItems();
        fail('expected ApiException');
      } on ApiException catch (e) {
        expect(e.message.length, lessThan(250));
        expect('$e', isNot(contains(secret)));
      }
    },
  );

  test(
    'D-19: report finalises explicitly (POST) before the read-only GET',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final calls = <String>[];
      final client = MockClient((req) async {
        calls.add('${req.method} ${req.url.path}');
        if (req.method == 'POST') {
          return http.Response(
            '{"id":"a1","status":"scored","total_items":0,"current":null,'
            '"remaining_seconds":0,"section_remaining_seconds":0,'
            '"item_remaining_seconds":null,"server_time":"2026-01-01T00:00:00Z"}',
            200,
          );
        }
        return http.Response(
          '{"attempt_id":"a1","status":"scored","items":[],"notice":"n"}',
          200,
        );
      });
      final gw = ApiExamGateway(
        baseUrl: Uri.parse('https://api.example.test'),
        token: () async => secret,
        prefs: prefs,
        clock: DateTime.now,
        client: client,
      );
      await gw.report('a1');
      expect(calls, [
        'POST /v1/exam-attempts/a1/finalize',
        'GET /v1/exam-attempts/a1/report',
      ]);
    },
  );
}
