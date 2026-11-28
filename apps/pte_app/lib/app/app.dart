import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../content/content_repository.dart';
import '../features/exam/exam_store.dart';
import '../features/home/home_screen.dart';
import 'settings.dart';

/// Dependencies, passed down explicitly. That keeps tests simple and avoids
/// a state-management package before one is actually needed.
class AppServices {
  AppServices({
    required this.settings,
    required this.content,
    required this.examStore,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now;

  final AppSettings settings;
  final ContentRepository content;
  final ExamStore examStore;

  /// Injected clock so exam timing can be tested.
  final DateTime Function() clock;

  static Future<AppServices> create() async {
    final prefs = await SharedPreferences.getInstance();
    return AppServices(
      settings: AppSettings(prefs),
      content: AssetContentRepository(),
      examStore: ExamStore(prefs),
    );
  }
}

class PteApp extends StatelessWidget {
  const PteApp({super.key, required this.services});
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PTE Expert',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1F5FAD)),
        useMaterial3: true,
      ),
      home: HomeScreen(services: services),
    );
  }
}
