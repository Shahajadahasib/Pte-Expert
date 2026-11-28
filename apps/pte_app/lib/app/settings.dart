import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pronunciation targets. Only en-US has phoneme-level diagnostics with the
/// currently documented Azure features (see docs/04).
enum PronunciationVariety { enUS, enGB, enAU }

/// The three independent language settings from the brief. Interface
/// language and explanation language are deliberately separate. PTE content
/// itself is always English.
class AppSettings extends ChangeNotifier {
  AppSettings(this._prefs);

  static const supportedUiLocales = ['en', 'hi', 'ne', 'bn', 'ur', 'zh', 'ar'];
  static const supportedExplanationLocales = supportedUiLocales;

  final SharedPreferences _prefs;

  String get uiLocale => _prefs.getString('ui_locale') ?? 'en';
  String get explanationLocale =>
      _prefs.getString('explanation_locale') ?? 'en';
  PronunciationVariety get pronunciationVariety =>
      PronunciationVariety.values.byName(
        _prefs.getString('pron_variety') ?? PronunciationVariety.enUS.name,
      );

  Future<void> setUiLocale(String v) async {
    await _prefs.setString('ui_locale', v);
    notifyListeners();
  }

  Future<void> setExplanationLocale(String v) async {
    await _prefs.setString('explanation_locale', v);
    notifyListeners();
  }

  Future<void> setPronunciationVariety(PronunciationVariety v) async {
    await _prefs.setString('pron_variety', v.name);
    notifyListeners();
  }
}
