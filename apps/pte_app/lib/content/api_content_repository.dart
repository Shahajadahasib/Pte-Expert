import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:pte_core/pte_core.dart';

import '../net/authorized_send.dart';
import 'content_repository.dart';
import 'item.dart';

/// Supplies the bearer token. In production this comes from the identity
/// provider's SDK (provider not chosen yet: docs/07 open question 7).
typedef TokenProvider = Future<String> Function();

class ApiException implements Exception {
  ApiException(this.statusCode, this.message);
  final int statusCode;
  final String message;
  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// The server's `detail` field, or a bounded excerpt of the body.
String apiDetail(http.Response r) {
  try {
    return '${(jsonDecode(r.body) as Map)['detail']}';
  } on Object {
    final b = r.body;
    return b.length > 200 ? '${b.substring(0, 200)}…' : b;
  }
}

/// Loads published practice items from `GET /v1/practice/items`, so content
/// can change without an app release.
class ApiContentRepository implements ContentRepository {
  ApiContentRepository({
    required this.baseUrl,
    required this.token,
    http.Client? client,
  }) : _http = client ?? http.Client();

  final Uri baseUrl;
  final TokenProvider token;
  final http.Client _http;
  List<Item>? _cache;

  @override
  Future<List<Item>> allItems() async {
    if (_cache != null) return _cache!;
    final res = await sendAuthorized(
      _http,
      'GET',
      baseUrl.resolve('/v1/practice/items'),
      token: await token(),
    );
    if (res.statusCode != 200) {
      throw ApiException(res.statusCode, apiDetail(res));
    }
    final list = jsonDecode(utf8.decode(res.bodyBytes)) as List;
    final items = <Item>[];
    for (final j in list.cast<Map<String, dynamic>>()) {
      // Skip task types this app version does not know, instead of crashing.
      // A newer server may add types before the app is updated.
      final type = TaskType.values.asNameMap()[j['task_type']];
      if (type == null) continue;
      items.add(
        Item(
          id: j['id'] as String,
          type: type,
          version: 1,
          topic: j['topic'] as String? ?? '',
          content: (j['content'] as Map).cast<String, Object?>(),
          answerKey: (j['answer_key'] as Map?)?.cast<String, Object?>(),
          modelAnswer: j['model_answer'] as String?,
          explanation: (j['explanation'] as Map?)?.cast<String, Object?>(),
        ),
      );
    }
    items.sort((a, b) => a.type.index.compareTo(b.type.index));
    return _cache = items;
  }

  @override
  Future<Item?> byId(String id) async {
    for (final i in await allItems()) {
      if (i.id == id) return i;
    }
    return null;
  }
}
