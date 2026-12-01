import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'item.dart';

/// Source of question-bank items.
///
/// The production implementation will call `GET /v1/practice/items` so that
/// content changes don't need an app release. The asset-backed version exists
/// only for development and offline demos.
abstract interface class ContentRepository {
  Future<List<Item>> allItems();
  Future<Item?> byId(String id);
}

class AssetContentRepository implements ContentRepository {
  AssetContentRepository({AssetBundle? bundle, this.paths = defaultPaths})
    : _bundle = bundle ?? rootBundle;

  static const defaultPaths = [
    'assets/content/sample_bank.json',
    'assets/content/listening_bank.json',
  ];
  final AssetBundle _bundle;
  final List<String> paths;
  List<Item>? _cache;

  @override
  Future<List<Item>> allItems() async {
    if (_cache != null) return _cache!;
    final items = <Item>[];
    for (final path in paths) {
      final raw = jsonDecode(await _bundle.loadString(path)) as Map;
      for (final j in raw['items'] as List) {
        items.add(Item.fromJson((j as Map).cast<String, Object?>()));
      }
    }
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
