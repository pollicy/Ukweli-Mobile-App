import 'package:flutter/foundation.dart';

import '../../../../data/repositories/chat_history_repository.dart';
import '../../../../data/repositories/preferences_repository.dart';
import '../../../../data/services/offline_stt_service.dart';
import '../../../../data/services/tiny_voca_tts_service.dart';
import '../../../../domain/models/app_language.dart';
import '../../../../domain/models/chat_session.dart';
import '../../../../domain/models/grounded_answer.dart';
import '../../../../domain/use_cases/ask_ukweli_use_case.dart';

/// ViewModel for the voice & chat Ask Ukweli experience with private on-device
/// chat history, one-tap chat deletion, and continual multi-turn memory.
class AskViewModel extends ChangeNotifier {
  AskViewModel({
    required this._askUseCase,
    required this._ttsService,
    required this._sttService,
    required this._preferencesRepository,
    required this._chatHistoryRepository,
  });

  final AskUkweliUseCase _askUseCase;
  final TinyVocaTtsService _ttsService;
  final SpeechToTextService _sttService;
  final PreferencesRepository _preferencesRepository;
  final ChatHistoryRepository _chatHistoryRepository;

  TinyVocaTtsService get ttsService => _ttsService;
  SpeechToTextService get sttService => _sttService;

  static const List<String> starterQuestions = [
    'My family says I must go back to my husband because bride price was paid. What can I do?',
    'My husband beats me and takes my market earnings. How do I get a Protection Order?',
    'My late husband\'s brothers want to sell our kibanja land. What are my rights?',
    'We never did kwanjula and he stopped paying school fees. Can I ask for child support?',
    'Someone is threatening to share my private photos on WhatsApp unless I pay.',
  ];

  final List<GroundedAnswer> _answers = [];
  List<GroundedAnswer> get answers => List.unmodifiable(_answers);

  List<ChatSession> _sessions = const [];
  List<ChatSession> get sessions => _sessions;

  ChatSession? _activeSession;
  ChatSession? get activeSession => _activeSession;

  bool _isThinking = false;
  bool get isThinking => _isThinking;

  String? _pendingQuestion;
  String? get pendingQuestion => _pendingQuestion;

  String _streamingPreview = '';
  String get streamingPreview => _streamingPreview;

  String? _bannerNotice;
  String? get bannerNotice => _bannerNotice;

  int _requestToken = 0;

  AppLanguage _selectedLanguage = AppLanguage.english;
  AppLanguage get selectedLanguage => _selectedLanguage;

  Future<void> initialize() async {
    _selectedLanguage = await _preferencesRepository.getLanguage();
    await refreshSessions();
    notifyListeners();
  }

  Future<void> refreshSessions() async {
    _sessions = await _chatHistoryRepository.listSessions();
    notifyListeners();
  }

  Future<void> startNewChat() async {
    _requestToken++;
    await _askUseCase.stopStreaming();
    await _ttsService.stop();
    await _sttService.cancelRecording();
    _activeSession = null;
    _answers.clear();
    _pendingQuestion = null;
    _streamingPreview = '';
    _isThinking = false;
    _bannerNotice = null;
    notifyListeners();
  }

  Future<void> openSession(ChatSession session) async {
    _requestToken++;
    await _askUseCase.stopStreaming();
    await _ttsService.stop();
    final turns = await _chatHistoryRepository.getTurns(session.id);
    _activeSession = session;
    _answers
      ..clear()
      ..addAll(turns);
    _pendingQuestion = null;
    _streamingPreview = '';
    _isThinking = false;
    _bannerNotice = null;
    notifyListeners();
  }

  Future<void> deleteSession(String sessionId) async {
    await _chatHistoryRepository.deleteSession(sessionId);
    if (_activeSession?.id == sessionId) {
      await startNewChat();
    }
    await refreshSessions();
  }

  Future<void> deleteAllChats() async {
    await _chatHistoryRepository.deleteAllSessions();
    await startNewChat();
    await refreshSessions();
  }

  Future<void> selectLanguage(AppLanguage language) async {
    _selectedLanguage = language;
    await _preferencesRepository.setLanguage(language);
    if (!language.isVoiceActive) {
      _bannerNotice =
          'You can already search ${language.englishName} words in our guide. Full ${language.englishName} voice is coming soon with our community partners.';
    } else {
      _bannerNotice = null;
    }
    notifyListeners();
  }

  void clearNotice() {
    _bannerNotice = null;
    notifyListeners();
  }

  Future<void> askQuestion(String rawText) async {
    final question = rawText.trim();
    if (question.isEmpty || _isThinking) return;

    final token = ++_requestToken;
    await _ttsService.stop();
    _isThinking = true;
    _pendingQuestion = question;
    _streamingPreview = '';
    _bannerNotice = null;
    notifyListeners();

    try {
      final memory = _chatHistoryRepository.buildMemory(_answers);
      final answer = await _askUseCase.executeStreaming(
        question,
        history: memory,
        onToken: (accumulated) {
          if (token != _requestToken) return;
          _streamingPreview = accumulated;
          notifyListeners();
        },
      );
      if (token != _requestToken) return;
      final turnIndex = _answers.length;
      _answers.add(answer);
      _activeSession = await _chatHistoryRepository.saveTurn(
        existingSession: _activeSession,
        turnIndex: turnIndex,
        turn: answer,
      );
      _sessions = await _chatHistoryRepository.listSessions();
    } catch (e) {
      if (token != _requestToken) return;
      _bannerNotice = 'Could not prepare a reply right now. Please try again.';
    } finally {
      if (token == _requestToken) {
        _isThinking = false;
        _pendingQuestion = null;
        _streamingPreview = '';
        notifyListeners();
      }
    }
  }

  /// Plays an answer aloud offline using bundled `tiny-voca` ONNX TTS.
  Future<void> listenToAnswer(GroundedAnswer answer) async {
    final voice = await _preferencesRepository.getTtsVoice();
    final speed = await _preferencesRepository.getTtsSpeed();
    await _ttsService.speak(
      itemId: answer.id,
      text: answer.toSpokenScript(),
      voiceId: voice,
      speed: speed,
    );
  }

  /// Toggles offline English microphone recording + transcription via `sherpa_onnx`.
  Future<void> toggleVoiceInput({required VoidCallback onNeedSttDownload}) async {
    final stt = _sttService.state.value;
    if (!stt.isReady) {
      _bannerNotice =
          'Voice typing is not set up yet. Open Settings to turn it on once over Wi-Fi, or type your question below.';
      notifyListeners();
      onNeedSttDownload();
      return;
    }

    if (stt.isRecording) {
      final transcript = await _sttService.stopAndTranscribe();
      if (transcript != null && transcript.isNotEmpty) {
        await askQuestion(transcript);
      } else {
        _bannerNotice = 'No speech heard clearly. Please try speaking again.';
        notifyListeners();
      }
    } else if (!stt.isTranscribing) {
      await _ttsService.stop();
      final started = await _sttService.startListening();
      if (!started && _sttService.state.value.errorMessage != null) {
        _bannerNotice = _sttService.state.value.errorMessage;
        notifyListeners();
      }
    }
  }

  /// Immediately clears the active screen and stops audio/mic/generation.
  Future<void> quickExit() async {
    _requestToken++;
    _activeSession = null;
    _answers.clear();
    _pendingQuestion = null;
    _streamingPreview = '';
    _isThinking = false;
    _bannerNotice = null;
    await _askUseCase.stopStreaming();
    await _ttsService.stop();
    await _sttService.cancelRecording();
    notifyListeners();
  }
}
