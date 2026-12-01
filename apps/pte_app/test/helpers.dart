import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:pte_app/app/app.dart';
import 'package:pte_app/app/settings.dart';
import 'package:pte_app/content/content_repository.dart';
import 'package:pte_app/content/item.dart';
import 'package:pte_app/features/exam/exam_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Loads the real sample bank synchronously (avoids async asset IO inside
/// the fake-async test zone).
List<Item> loadSampleItems({String file = 'assets/content/sample_bank.json'}) {
  final raw = jsonDecode(File(file).readAsStringSync()) as Map<String, dynamic>;
  return [
    for (final j in raw['items'] as List)
      Item.fromJson((j as Map).cast<String, Object?>()),
  ];
}

/// The original listening bank (FT2-E).
List<Item> loadListeningItems() =>
    loadSampleItems(file: 'assets/content/listening_bank.json');

class MemoryContentRepository implements ContentRepository {
  MemoryContentRepository(this.items);
  final List<Item> items;
  @override
  Future<List<Item>> allItems() async => items;
  @override
  Future<Item?> byId(String id) async {
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }
}

/// Controllable clock for exam timing tests.
class FakeClock {
  FakeClock(this.now);
  DateTime now;
  void advance(Duration d) => now = now.add(d);
}

Future<AppServices> testServices({
  FakeClock? clock,
  Map<String, Object> prefs = const {},
  bool listening = false,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  final c = clock ?? FakeClock(DateTime.utc(2026, 1, 1, 9));
  return AppServices(
    settings: AppSettings(p),
    content: MemoryContentRepository([
      ...loadSampleItems(),
      if (listening) ...loadListeningItems(),
    ]),
    examStore: ExamStore(p),
    clock: () => c.now,
  );
}

Widget wrap(Widget child) => MaterialApp(home: child);

/// Tall test surface so lazily-built list children (e.g. the Check button)
/// exist without scrolling.
void useTallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

bool fileExists(String path) => File(path).existsSync();
