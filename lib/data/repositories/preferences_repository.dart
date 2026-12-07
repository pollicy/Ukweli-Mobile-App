import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/app_language.dart';

/// Stores ONLY non-sensitive app configuration (GitHub KB URL, periodic check
/// timestamp, TTS voice/speed, UI language). Never persists chat messages.
class PreferencesRepository {
  PreferencesRepository({this._prefs});

  static const String _keyGithubUrl = 'kb_github_manifest_url';
  static const String _keyLastCheckIso = 'kb_last_check_iso';
  static const String _keyTtsVoice = 'tts_voice_id';
  static const String _keyTtsSpeed = 'tts_speed';
  static const String _keyLanguage = 'app_language_code';
  static const String _keySelectedGemma = 'selected_gemma_model_id';
  static const String _keyOnboardingDone = 'has_completed_onboarding';
  static const String _keyFactCheckBaseUrl = 'fact_check_base_url';

  /// Periodic reminder window: gently check when online every 7 days.
  static const Duration updateCheckInterval = Duration(days: 7);

  SharedPreferences? _prefs;

  Future<SharedPreferences> _instance() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<String> getGithubManifestUrl() async {
    final prefs = await _instance();
    return prefs.getString(_keyGithubUrl) ?? '';
  }

  Future<void> setGithubManifestUrl(String url) async {
    final prefs = await _instance();
    await prefs.setString(_keyGithubUrl, url.trim());
  }

  Future<DateTime?> getLastKbCheckAt() async {
    final prefs = await _instance();
    final iso = prefs.getString(_keyLastCheckIso);
    return iso == null ? null : DateTime.tryParse(iso);
  }

  Future<void> markKbCheckedNow() async {
    final prefs = await _instance();
    await prefs.setString(
      _keyLastCheckIso,
      DateTime.now().toUtc().toIso8601String(),
    );
  }

  Future<bool> isPeriodicUpdateCheckDue() async {
    final url = await getGithubManifestUrl();
    if (url.isEmpty) return false;
    final last = await getLastKbCheckAt();
    if (last == null) return true;
    return DateTime.now().toUtc().difference(last) >= updateCheckInterval;
  }

  Future<String> getTtsVoice() async {
    final prefs = await _instance();
    return prefs.getString(_keyTtsVoice) ?? 'F2';
  }

  Future<void> setTtsVoice(String voice) async {
    final prefs = await _instance();
    await prefs.setString(_keyTtsVoice, voice);
  }

  Future<double> getTtsSpeed() async {
    final prefs = await _instance();
    return prefs.getDouble(_keyTtsSpeed) ?? 0.96;
  }

  Future<void> setTtsSpeed(double speed) async {
    final prefs = await _instance();
    await prefs.setDouble(_keyTtsSpeed, speed.clamp(0.75, 1.30));
  }

  Future<AppLanguage> getLanguage() async {
    final prefs = await _instance();
    return AppLanguage.fromCode(prefs.getString(_keyLanguage) ?? 'en');
  }

  Future<void> setLanguage(AppLanguage language) async {
    final prefs = await _instance();
    await prefs.setString(_keyLanguage, language.code);
  }

  Future<String> getSelectedGemmaModelId() async {
    final prefs = await _instance();
    return prefs.getString(_keySelectedGemma) ?? 'gemma-3-1b-it';
  }

  Future<void> setSelectedGemmaModelId(String id) async {
    final prefs = await _instance();
    await prefs.setString(_keySelectedGemma, id);
  }

  Future<bool> hasCompletedOnboarding() async {
    final prefs = await _instance();
    return prefs.getBool(_keyOnboardingDone) ?? false;
  }

  Future<void> setOnboardingCompleted(bool value) async {
    final prefs = await _instance();
    await prefs.setBool(_keyOnboardingDone, value);
  }

  /// Stores ONLY the non-secret server base URL (never the API key).
  Future<String> getFactCheckBaseUrl() async {
    final prefs = await _instance();
    return prefs.getString(_keyFactCheckBaseUrl) ?? '';
  }

  Future<void> setFactCheckBaseUrl(String url) async {
    final prefs = await _instance();
    await prefs.setString(_keyFactCheckBaseUrl, url.trim());
  }
}
