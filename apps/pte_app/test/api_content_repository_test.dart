import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pte_app/content/api_content_repository.dart';
import 'package:pte_core/pte_core.dart';

void main() {
  final payload = [
    {
      'id': 'b-id',
      'version_id': 'v',
      'task_type': 'reorderParagraphs',
      'topic': 't',
      'content': {
        'paragraphs': {'P1': 'a', 'P2': 'b'},
        'shuffled': ['P2', 'P1'],
      },
      'answer_key': {
        'order': ['P1', 'P2'],
      },
      'model_answer': null,
      'explanation': {'summary': 's'},
    },
    {
      'id': 'a-id',
      'version_id': 'v',
      'task_type': 'summarizeWrittenText',
      'topic': null,
      'content': {'passage': 'Some text — with unicode'},
      'answer_key': {},
      'model_answer': 'm',
      'explanation': {},
    },
    {
      'id': 'future',
      'version_id': 'v',
      'task_type': 'someFutureTaskType',
      'topic': null,
      'content': {},
      'answer_key': {},
      'model_answer': null,
      'explanation': {},
    },
  ];

  test('maps API items, sends bearer token, sorts in exam order', () async {
    late http.Request seen;
    final repo = ApiContentRepository(
      baseUrl: Uri.parse('http://api.test'),
      token: () async => 'tok',
      client: MockClient((req) async {
        seen = req;
        return http.Response.bytes(
          utf8.encode(jsonEncode(payload)),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final items = await repo.allItems();
    expect(seen.url.path, '/v1/practice/items');
    expect(seen.headers['Authorization'], 'Bearer tok');
    expect(items.map((i) => i.type), [
      TaskType.summarizeWrittenText,
      TaskType.reorderParagraphs,
    ]); // unknown type skipped, official order
    expect(items.first.passage, contains('—'));
    expect((await repo.byId('b-id'))!.answerKey, {
      'order': ['P1', 'P2'],
    });
  });

  test('surfaces HTTP errors', () async {
    final repo = ApiContentRepository(
      baseUrl: Uri.parse('http://api.test'),
      token: () async => 'bad',
      client: MockClient((_) async => http.Response('invalid token', 401)),
    );
    expect(repo.allItems(), throwsA(isA<ApiException>()));
  });
}
