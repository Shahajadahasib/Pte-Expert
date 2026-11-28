import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../content/api_content_repository.dart';
import '../content/content_repository.dart';
import '../features/exam/api_exam_gateway.dart';
import '../features/exam/exam_gateway.dart';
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
    ExamGateway? examGateway,
  }) : clock = clock ?? DateTime.now {
    this.examGateway =
        examGateway ??
        LocalExamGateway(content: content, store: examStore, clock: this.clock);
  }

  final AppSettings settings;
  final ContentRepository content;
  final ExamStore examStore;

  /// Injected clock so exam timing can be tested.
  final DateTime Function() clock;

  /// Where exams run: on the device, or on the server (authoritative).
  late final ExamGateway examGateway;

  static Future<AppServices> create() async {
    final prefs = await SharedPreferences.getInstance();
    const url = String.fromEnvironment('PTE_API_URL');
    const devToken = String.fromEnvironment('PTE_DEV_TOKEN');
    return AppServices(
      settings: AppSettings(prefs),
      content: _contentRepository(),
      examStore: ExamStore(prefs),
      examGateway: url.isEmpty
          ? null
          : ApiExamGateway(
              baseUrl: Uri.parse(url),
              token: () async => devToken,
              prefs: prefs,
              clock: DateTime.now,
            ),
    );
  }
}

/// Build-time configuration:
///   flutter run --dart-define=PTE_API_URL=http://localhost:8000 \
///               --dart-define=PTE_DEV_TOKEN=`dev-jwt`
/// Without PTE_API_URL the app uses the bundled offline sample bank.
/// PTE_DEV_TOKEN is for local development only. Production builds must get
/// tokens from the identity provider, never from a compiled-in constant.
ContentRepository _contentRepository() {
  const url = String.fromEnvironment('PTE_API_URL');
  const devToken = String.fromEnvironment('PTE_DEV_TOKEN');
  if (url.isEmpty) return AssetContentRepository();
  return ApiContentRepository(
    baseUrl: Uri.parse(url),
    token: () async => devToken,
  );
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
