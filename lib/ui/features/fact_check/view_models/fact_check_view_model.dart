import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../data/repositories/preferences_repository.dart';
import '../../../../data/services/fact_check_service.dart';
import '../../../../data/services/tiny_voca_tts_service.dart';
import '../../../../domain/models/fact_check_models.dart';

enum FactCheckItemKind { result, refusal, error }

/// Single completed entry in the user's in-memory fact-checking session.
class FactCheckThreadItem {
  const FactCheckThreadItem({
    required this.id,
    required this.claim,
    required this.language,
    required this.kind,
    required this.createdAt,
    this.result,
    this.message,
    this.resetAt,
    this.isFollowUp = false,
  });

  final String id;
  final String claim;
  final FactCheckLanguage language;
  final FactCheckItemKind kind;
  final DateTime createdAt;
  final FactCheckResult? result;
  final String? message;
  final DateTime? resetAt;
  final bool isFollowUp;
}

/// ViewModel managing Ukweli's live online claim verification stream,
/// follow-up context snapshots, server base URL configuration, and TTS playback.
class FactCheckViewModel extends ChangeNotifier {
  FactCheckViewModel({
    required this._service,
    required this._preferencesRepository,
    required this._ttsService,
  });

  final FactCheckService _service;
  final PreferencesRepository _preferencesRepository;
  final TinyVocaTtsService _ttsService;

  TinyVocaTtsService get ttsService => _ttsService;

  static const List<String> sampleClaims = [
    'Under Ugandan law, sharing someone\'s private photos on WhatsApp without consent is illegal.',
    'Uganda\'s Constitutional Court struck down the Computer Misuse Amendment Act 2022.',
    'You must pay money to get Police Form 3 (PF3) at Ugandan police stations.',
  ];

  String _baseUrl = '';
  String get baseUrl => _baseUrl;

  bool get hasApiKey => _service.hasConfiguredApiKey;
  bool get isReadyToVerify => hasApiKey && _baseUrl.trim().isNotEmpty;

  FactCheckLanguage _language = FactCheckLanguage.english;
  FactCheckLanguage get language => _language;

  bool _isVerifying = false;
  bool get isVerifying => _isVerifying;

  String? _pendingClaim;
  String? get pendingClaim => _pendingClaim;

  String _currentStage = '';
  String get currentStage => _currentStage;

  String _statusMessage = '';
  String get statusMessage => _statusMessage;

  List<String> _liveQueries = const [];
  List<String> get liveQueries => _liveQueries;

  int _sourcesFound = 0;
  int get sourcesFound => _sourcesFound;

  String? _liveImageAnalysis;
  String? get liveImageAnalysis => _liveImageAnalysis;

  FactCheckResult? _followUpTarget;
  FactCheckResult? get followUpTarget => _followUpTarget;

  final List<FactCheckThreadItem> _items = [];
  List<FactCheckThreadItem> get items => List.unmodifiable(_items);

  StreamSubscription<FactCheckStreamEvent>? _activeSub;
  int _requestToken = 0;

  Future<void> initialize() async {
    final saved = await _preferencesRepository.getFactCheckBaseUrl();
    _baseUrl = saved.isNotEmpty ? saved : _service.defaultBaseUrl;
    notifyListeners();
  }

  Future<void> saveBaseUrl(String rawUrl) async {
    final trimmed = rawUrl.trim();
    _baseUrl = trimmed;
    await _preferencesRepository.setFactCheckBaseUrl(trimmed);
    notifyListeners();
  }

  void selectLanguage(FactCheckLanguage lang) {
    if (_language == lang) return;
    _language = lang;
    notifyListeners();
  }

  void startFollowUpOn(FactCheckResult result) {
    _followUpTarget = result;
    notifyListeners();
  }

  void clearFollowUpTarget() {
    if (_followUpTarget == null) return;
    _followUpTarget = null;
    notifyListeners();
  }

  /// Cancels any active verification stream immediately.
  Future<void> cancelVerification() async {
    _requestToken++;
    await _activeSub?.cancel();
    _activeSub = null;
    _service.cancelActiveVerification();
    if (_isVerifying) {
      _isVerifying = false;
      _pendingClaim = null;
      _currentStage = '';
      _statusMessage = '';
      _liveQueries = const [];
      _sourcesFound = 0;
      _liveImageAnalysis = null;
      notifyListeners();
    }
  }

  /// Submits a claim (and optional follow-up context) and streams NDJSON
  /// progress events until a terminal `result`, `refusal`, or `error` arrives.
  Future<void> verifyClaim(String rawClaim) async {
    final claim = rawClaim.trim();
    if (claim.isEmpty || _isVerifying) return;

    await _ttsService.stop();
    final token = ++_requestToken;
    final followUpContext = _followUpTarget != null
        ? FactCheckFollowUpContext.fromResult(_followUpTarget!)
        : null;
    final isFollowUp = followUpContext != null;

    _isVerifying = true;
    _pendingClaim = claim;
    _currentStage = 'connecting';
    _statusMessage = 'Connecting to Ukweli verification server…';
    _liveQueries = const [];
    _sourcesFound = 0;
    _liveImageAnalysis = null;
    _followUpTarget = null;
    notifyListeners();

    final completer = Completer<void>();

    final stream = _service.verifyClaim(
      baseUrl: _baseUrl,
      claim: claim,
      language: _language,
      context: followUpContext,
    );

    _activeSub = stream.listen(
      (event) {
        if (token != _requestToken) return;
        switch (event) {
          case FactCheckStatusEvent(:final stage, :final message):
            _currentStage = stage;
            _statusMessage = message.isNotEmpty
                ? message
                : _friendlyStageLabel(stage);
            notifyListeners();
          case FactCheckQueriesEvent(:final queries):
            _liveQueries = queries;
            notifyListeners();
          case FactCheckFoundEvent(:final total):
            _sourcesFound = total;
            notifyListeners();
          case FactCheckImageEvent(:final analysis):
            _liveImageAnalysis = analysis;
            notifyListeners();
          case FactCheckResultEvent(:final result):
            _items.add(
              FactCheckThreadItem(
                id: 'fc_${DateTime.now().microsecondsSinceEpoch}',
                claim: claim,
                language: _language,
                kind: FactCheckItemKind.result,
                createdAt: DateTime.now(),
                result: result,
                isFollowUp: isFollowUp,
              ),
            );
            _finishRun(token);
          case FactCheckRefusalEvent(:final message):
            _items.add(
              FactCheckThreadItem(
                id: 'fc_${DateTime.now().microsecondsSinceEpoch}',
                claim: claim,
                language: _language,
                kind: FactCheckItemKind.refusal,
                createdAt: DateTime.now(),
                message: message,
                isFollowUp: isFollowUp,
              ),
            );
            _finishRun(token);
          case FactCheckErrorEvent(:final message):
            _items.add(
              FactCheckThreadItem(
                id: 'fc_${DateTime.now().microsecondsSinceEpoch}',
                claim: claim,
                language: _language,
                kind: FactCheckItemKind.error,
                createdAt: DateTime.now(),
                message: message,
                isFollowUp: isFollowUp,
              ),
            );
            _finishRun(token);
        }
      },
      onError: (Object error) {
        if (token != _requestToken) return;
        final msg = error is FactCheckException
            ? error.message
            : 'Could not complete verification. Please check your connection and try again.';
        final resetAt = error is FactCheckException ? error.resetAt : null;
        _items.add(
          FactCheckThreadItem(
            id: 'fc_${DateTime.now().microsecondsSinceEpoch}',
            claim: claim,
            language: _language,
            kind: FactCheckItemKind.error,
            createdAt: DateTime.now(),
            message: msg,
            resetAt: resetAt,
            isFollowUp: isFollowUp,
          ),
        );
        _finishRun(token);
        if (!completer.isCompleted) completer.complete();
      },
      onDone: () {
        if (token == _requestToken && _isVerifying) {
          _finishRun(token);
        }
        if (!completer.isCompleted) completer.complete();
      },
      cancelOnError: true,
    );

    await completer.future;
  }

  void _finishRun(int token) {
    if (token != _requestToken) return;
    _activeSub = null;
    _isVerifying = false;
    _pendingClaim = null;
    _currentStage = '';
    _statusMessage = '';
    _liveQueries = const [];
    _sourcesFound = 0;
    _liveImageAnalysis = null;
    notifyListeners();
  }

  Future<void> listenToResult(String itemId, FactCheckResult result) async {
    final voice = await _preferencesRepository.getTtsVoice();
    final speed = await _preferencesRepository.getTtsSpeed();
    await _ttsService.speak(
      itemId: itemId,
      text: result.toSpokenScript(),
      voiceId: voice,
      speed: speed,
    );
  }

  /// Clears all fact-check results and cancels any in-flight verification.
  Future<void> clearSession() async {
    await cancelVerification();
    await _ttsService.stop();
    _items.clear();
    _followUpTarget = null;
    notifyListeners();
  }

  static String _friendlyStageLabel(String stage) {
    return switch (stage.toLowerCase()) {
      'guardrail' => 'Checking your request…',
      'image' => 'Analyzing image…',
      'analyzing' => 'Breaking down the claim…',
      'searching' => 'Searching trusted sources…',
      'refining' => 'Cross-checking evidence…',
      'synthesizing' => 'Preparing verdict and sources…',
      'done' => 'Finishing verification…',
      _ => 'Verifying claim…',
    };
  }

  @override
  void dispose() {
    _activeSub?.cancel();
    _service.cancelActiveVerification();
    super.dispose();
  }
}
