import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audio/audio_service.dart';
import '../config/build_config.dart';
import '../content/api_content_repository.dart';
import '../content/content_repository.dart';
import '../features/exam/api_exam_gateway.dart';
import '../features/exam/exam_gateway.dart';
import '../features/exam/exam_store.dart';
import '../features/home/home_screen.dart';
import '../features/teacher/practice_history.dart';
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
    AudioService? audio,
    PracticeHistory? history,
  }) : clock = clock ?? DateTime.now,
       audio = audio ?? AudioService.unavailable(),
       history = history ?? PracticeHistory.memory() {
    this.examGateway =
        examGateway ??
        LocalExamGateway(content: content, store: examStore, clock: this.clock);
  }

  final AppSettings settings;
  final ContentRepository content;
  final ExamStore examStore;

  /// Injected clock so exam timing can be tested.
  final DateTime Function() clock;

  /// Prompt audio (listening tasks). Tests inject a fake backend.
  final AudioService audio;

  /// Practice attempts and mistakes (on this device).
  final PracticeHistory history;

  /// Where exams run: on the device, or on the server (authoritative).
  late final ExamGateway examGateway;

  /// [allowPersonal] is true only from `lib/main_personal.dart`.
  static Future<AppServices> create({bool allowPersonal = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final config = BuildConfig.resolve(
      isRelease: kReleaseMode,
      apiUrl: const String.fromEnvironment('PTE_API_URL'),
      devToken: const String.fromEnvironment('PTE_DEV_TOKEN'),
      purpose: const String.fromEnvironment('PTE_BUILD_PURPOSE'),
      allowPersonal: allowPersonal,
    );
    final api = config.apiUrl;
    final audio = await AudioService.platform();
    Future<String> token() async => config.devToken;
    return AppServices(
      settings: AppSettings(prefs),
      content: api == null
          ? AssetContentRepository()
          : ApiContentRepository(baseUrl: api, token: token),
      examStore: ExamStore(prefs),
      audio: audio,
      history: PracticeHistory(prefs),
      examGateway: api == null
          ? null
          : ApiExamGateway(
              baseUrl: api,
              token: token,
              prefs: prefs,
              clock: DateTime.now,
            ),
    );
  }
}

/// Build-time configuration: see `lib/config/build_config.dart`.
///   flutter run --dart-define=PTE_API_URL=http://localhost:8000 \
///               --dart-define=PTE_DEV_TOKEN=`dev-jwt`
/// Without PTE_API_URL the app uses the bundled offline sample bank.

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
