import 'package:flutter/foundation.dart';

import '../../../../data/repositories/knowledge_repository.dart';
import '../../../../data/repositories/preferences_repository.dart';
import '../../../../data/services/gemma_llm_service.dart';
import '../../../../data/services/offline_stt_service.dart';
import '../../../../data/services/tiny_voca_tts_service.dart';
import '../../../../domain/models/kb_sync_models.dart';

/// ViewModel managing Ukweli's on-device models (Gemma 3, bundled tiny-voca
/// TTS, Sherpa-ONNX offline STT) and periodic GitHub Knowledge Base updates.
class OfflineHubViewModel extends ChangeNotifier {
  OfflineHubViewModel({
    required this._knowledgeRepository,
    required this._preferencesRepository,
    required this._gemmaService,
    required this._ttsService,
    required this._sttService,
    required this._onKnowledgeUpdated,
  });

  final KnowledgeRepository _knowledgeRepository;
  final PreferencesRepository _preferencesRepository;
  final GemmaLlmService _gemmaService;
  final TinyVocaTtsService _ttsService;
  final SpeechToTextService _sttService;
  final VoidCallback _onKnowledgeUpdated;

  GemmaLlmService get gemmaService => _gemmaService;
  TinyVocaTtsService get ttsService => _ttsService;
  SpeechToTextService get sttService => _sttService;

  KbStats? _kbStats;
  KbStats? get kbStats => _kbStats;

  String _githubUrl = '';
  String get githubUrl => _githubUrl;

  DateTime? _lastCheckedAt;
  DateTime? get lastCheckedAt => _lastCheckedAt;

  bool _isCheckingUpdate = false;
  bool get isCheckingUpdate => _isCheckingUpdate;

  bool _isApplyingUpdate = false;
  bool get isApplyingUpdate => _isApplyingUpdate;

  KbManifest? _availableUpdate;
  KbManifest? get availableUpdate => _availableUpdate;

  String? _syncMessage;
  String? get syncMessage => _syncMessage;

  bool _syncIsError = false;
  bool get syncIsError => _syncIsError;

  String _ttsVoice = 'F2';
  String get ttsVoice => _ttsVoice;

  double _ttsSpeed = 0.96;
  double get ttsSpeed => _ttsSpeed;

  Future<void> initialize() async {
    _kbStats = await _knowledgeRepository.getStats();
    _githubUrl = await _preferencesRepository.getGithubManifestUrl();
    _lastCheckedAt = await _preferencesRepository.getLastKbCheckAt();
    _ttsVoice = await _preferencesRepository.getTtsVoice();
    _ttsSpeed = await _preferencesRepository.getTtsSpeed();
    final selectedGemma = await _preferencesRepository.getSelectedGemmaModelId();
    notifyListeners();

    // Warm up model status checks without blocking first paint.
    await Future.wait([
      _gemmaService.initialize(preferredModelId: selectedGemma),
      _sttService.initialize(),
    ]);

    // Gentle periodic check if 7+ days have passed AND a GitHub URL is set.
    if (await _preferencesRepository.isPeriodicUpdateCheckDue()) {
      await checkForUpdates(silentIfOffline: true);
    }
  }

  Future<void> saveGithubUrl(String rawUrl) async {
    _githubUrl = rawUrl.trim();
    await _preferencesRepository.setGithubManifestUrl(_githubUrl);
    _availableUpdate = null;
    _syncMessage = _githubUrl.isEmpty
        ? 'Community update link cleared.'
        : 'Update link saved. Tap "Check for Updates" whenever you have internet.';
    _syncIsError = false;
    notifyListeners();
  }

  Future<void> checkForUpdates({bool silentIfOffline = false}) async {
    if (_isCheckingUpdate) return;
    _isCheckingUpdate = true;
    _syncMessage = null;
    _syncIsError = false;
    notifyListeners();

    try {
      final result = await _knowledgeRepository.checkForGitHubUpdate(
        urlOverride: _githubUrl,
      );
      _lastCheckedAt = await _preferencesRepository.getLastKbCheckAt();
      if (result.errorMessage != null) {
        if (!silentIfOffline) {
          _syncMessage = result.errorMessage;
          _syncIsError = true;
        }
      } else if (result.hasUpdate && result.remoteManifest != null) {
        _availableUpdate = result.remoteManifest;
        _syncMessage =
            'Edition ${result.remoteManifest!.latestVersion} (${result.remoteManifest!.humanSize}) is ready to download.';
        _syncIsError = false;
      } else {
        _availableUpdate = null;
        if (!silentIfOffline) {
          _syncMessage =
              'Your guides and support contacts (Edition ${result.localVersion}) are up to date.';
          _syncIsError = false;
        }
      }
    } finally {
      _isCheckingUpdate = false;
      notifyListeners();
    }
  }

  Future<void> applyAvailableUpdate() async {
    final manifest = _availableUpdate;
    if (manifest == null || _isApplyingUpdate) return;

    _isApplyingUpdate = true;
    _syncMessage = 'Downloading Edition ${manifest.latestVersion}…';
    _syncIsError = false;
    notifyListeners();

    try {
      _kbStats = await _knowledgeRepository.applyGitHubUpdate(
        manifest,
        urlOverride: _githubUrl,
      );
      _availableUpdate = null;
      _lastCheckedAt = await _preferencesRepository.getLastKbCheckAt();
      _syncMessage =
          'Updated to Edition ${_kbStats!.packVersion} (${_kbStats!.totalChunks} guides and ${_kbStats!.referralCount} support contacts saved offline).';
      _syncIsError = false;
      _onKnowledgeUpdated();
    } catch (e) {
      _syncMessage = 'Update could not be applied: $e';
      _syncIsError = true;
    } finally {
      _isApplyingUpdate = false;
      notifyListeners();
    }
  }

  Future<void> setTtsVoice(String voiceId) async {
    _ttsVoice = voiceId;
    await _preferencesRepository.setTtsVoice(voiceId);
    notifyListeners();
  }

  Future<void> setTtsSpeed(double speed) async {
    _ttsSpeed = speed;
    await _preferencesRepository.setTtsSpeed(speed);
    notifyListeners();
  }

  Future<void> testTinyVocaVoice() async {
    await _ttsService.speak(
      itemId: 'tiny_voca_voice_test',
      text:
          'Hello sister. This is Ukweli speaking completely offline on your phone. You do not walk alone.',
      voiceId: _ttsVoice,
      speed: _ttsSpeed,
    );
  }

  Future<void> downloadGemma(GemmaModelOption option, {String? hfToken}) async {
    await _preferencesRepository.setSelectedGemmaModelId(option.id);
    await _gemmaService.downloadModel(option, hfToken: hfToken);
  }

  Future<void> removeGemma() => _gemmaService.uninstallAllModels();

  Future<void> downloadOfflineStt() => _sttService.downloadEnglishModel();

  Future<void> removeOfflineStt() => _sttService.uninstallModel();
}
