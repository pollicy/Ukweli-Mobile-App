import 'package:material_ui/material_ui.dart';

import 'data/repositories/chat_history_repository.dart';
import 'data/repositories/knowledge_repository.dart';
import 'data/repositories/preferences_repository.dart';
import 'data/services/fact_check_service.dart';
import 'data/services/gemma_llm_service.dart';
import 'data/services/github_kb_sync_service.dart';
import 'data/services/local_chat_database.dart';
import 'data/services/local_kb_database.dart';
import 'data/services/offline_stt_service.dart';
import 'data/services/tiny_voca_tts_service.dart';
import 'domain/use_cases/ask_ukweli_use_case.dart';
import 'ui/core/theme/ukweli_theme.dart';
import 'ui/features/ask/view_models/ask_view_model.dart';
import 'ui/features/fact_check/view_models/fact_check_view_model.dart';
import 'ui/features/library/view_models/library_view_model.dart';
import 'ui/features/onboarding/views/gemma_setup_screen.dart';
import 'ui/features/onboarding/views/starter_screen.dart';
import 'ui/features/onboarding/views/ukweli_splash_screen.dart';
import 'ui/features/settings/view_models/offline_hub_view_model.dart';
import 'ui/features/shell/ukweli_shell.dart';
import 'ui/features/support/view_models/support_view_model.dart';

enum _AppStage { loading, starter, gemmaSetup, mainApp }

/// Root Ukweli Flutter application wiring dependencies cleanly across layers.
class UkweliApp extends StatefulWidget {
  const UkweliApp({
    super.key,
    this.databaseOverride,
    this.chatDatabaseOverride,
    this.preferencesOverride,
    this.ttsServiceOverride,
    this.sttServiceOverride,
    this.gemmaServiceOverride,
    this.factCheckServiceOverride,
    this.skipStarterForTest = false,
    this.returningSplashDuration = const Duration(milliseconds: 1600),
  });

  final LocalKbDatabase? databaseOverride;
  final LocalChatDatabase? chatDatabaseOverride;
  final PreferencesRepository? preferencesOverride;
  final TinyVocaTtsService? ttsServiceOverride;
  final SpeechToTextService? sttServiceOverride;
  final GemmaLlmService? gemmaServiceOverride;
  final FactCheckService? factCheckServiceOverride;
  final bool skipStarterForTest;
  final Duration returningSplashDuration;

  @override
  State<UkweliApp> createState() => _UkweliAppState();
}

class _UkweliAppState extends State<UkweliApp> {
  late final LocalKbDatabase _database;
  late final LocalChatDatabase _chatDatabase;
  late final ChatHistoryRepository _chatHistoryRepository;
  late final PreferencesRepository _preferences;
  late final GitHubKbSyncService _syncService;
  late final KnowledgeRepository _knowledgeRepository;
  late final GemmaLlmService _gemmaService;
  late final TinyVocaTtsService _ttsService;
  late final SpeechToTextService _sttService;
  late final FactCheckService _factCheckService;
  late final AskUkweliUseCase _askUseCase;

  late final AskViewModel _askViewModel;
  late final SupportViewModel _supportViewModel;
  late final FactCheckViewModel _factCheckViewModel;
  late final LibraryViewModel _libraryViewModel;
  late final OfflineHubViewModel _offlineHubViewModel;

  _AppStage _stage = _AppStage.loading;
  bool _shouldShowTour = false;

  @override
  void initState() {
    super.initState();
    _database = widget.databaseOverride ?? LocalKbDatabase();
    _chatDatabase = widget.chatDatabaseOverride ?? LocalChatDatabase();
    _chatHistoryRepository = ChatHistoryRepository(database: _chatDatabase);
    _preferences = widget.preferencesOverride ?? PreferencesRepository();
    _syncService = GitHubKbSyncService();
    _knowledgeRepository = KnowledgeRepository(
      database: _database,
      syncService: _syncService,
      preferences: _preferences,
    );
    _gemmaService = widget.gemmaServiceOverride ?? GemmaLlmService();
    _ttsService = widget.ttsServiceOverride ?? TinyVocaTtsService();
    _sttService = widget.sttServiceOverride ?? SherpaOnnxSttService();
    _factCheckService = widget.factCheckServiceOverride ?? FactCheckService();

    _askUseCase = AskUkweliUseCase(
      knowledgeRepository: _knowledgeRepository,
      gemmaService: _gemmaService,
    );

    _askViewModel = AskViewModel(
      askUseCase: _askUseCase,
      ttsService: _ttsService,
      sttService: _sttService,
      preferencesRepository: _preferences,
      chatHistoryRepository: _chatHistoryRepository,
    );
    _supportViewModel = SupportViewModel(
      knowledgeRepository: _knowledgeRepository,
    );
    _factCheckViewModel = FactCheckViewModel(
      service: _factCheckService,
      preferencesRepository: _preferences,
      ttsService: _ttsService,
    );
    _libraryViewModel = LibraryViewModel(
      knowledgeRepository: _knowledgeRepository,
      ttsService: _ttsService,
      preferencesRepository: _preferences,
    );
    _offlineHubViewModel = OfflineHubViewModel(
      knowledgeRepository: _knowledgeRepository,
      preferencesRepository: _preferences,
      gemmaService: _gemmaService,
      ttsService: _ttsService,
      sttService: _sttService,
      onKnowledgeUpdated: () {
        _supportViewModel.load();
        _libraryViewModel.load();
      },
    );

    _stage = widget.skipStarterForTest ? _AppStage.mainApp : _AppStage.loading;
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final startedAt = DateTime.now();
    try {
      await Future.wait([
        _askViewModel.initialize(),
        _supportViewModel.load(),
        _factCheckViewModel.initialize(),
        _libraryViewModel.load(),
        _offlineHubViewModel.initialize(),
      ]);
    } catch (e, st) {
      debugPrint('[Ukweli Bootstrap] Initialization error: $e\n$st');
    }

    var completedTour = widget.skipStarterForTest;
    if (!completedTour) {
      try {
        completedTour = await _preferences.hasCompletedOnboarding();
      } catch (e) {
        debugPrint('[Ukweli Bootstrap] Preferences read error: $e');
      }
    }
    final gemmaReady = _gemmaService.state.value.isReady;

    // When setup is already completed, keep the branded Ukweli start screen
    // ("Ukweli" + artwork + "created by Pollicy") visible briefly every launch
    // before transitioning smoothly into the home page.
    if (!widget.skipStarterForTest && gemmaReady && completedTour) {
      final elapsed = DateTime.now().difference(startedAt);
      final remaining = widget.returningSplashDuration - elapsed;
      if (remaining > Duration.zero) {
        await Future<void>.delayed(remaining);
      }
    }

    if (!mounted) return;
    setState(() {
      _shouldShowTour = !completedTour;
      if (widget.skipStarterForTest) {
        _stage = _AppStage.mainApp;
      } else if (gemmaReady && completedTour) {
        _stage = _AppStage.mainApp;
      } else {
        _stage = _AppStage.starter;
      }
    });
  }

  void _handleStarterContinue() {
    if (_gemmaService.state.value.isReady) {
      setState(() => _stage = _AppStage.mainApp);
    } else {
      setState(() => _stage = _AppStage.gemmaSetup);
    }
  }

  void _handleGemmaReady() {
    setState(() => _stage = _AppStage.mainApp);
  }

  Future<void> _handleTourCompleted() async {
    await _preferences.setOnboardingCompleted(true);
    if (mounted) {
      setState(() => _shouldShowTour = false);
    }
  }

  @override
  void dispose() {
    _askViewModel.dispose();
    _supportViewModel.dispose();
    _factCheckViewModel.dispose();
    _libraryViewModel.dispose();
    _offlineHubViewModel.dispose();
    if (widget.ttsServiceOverride == null) {
      _ttsService.dispose();
    }
    if (widget.sttServiceOverride == null) {
      _sttService.dispose();
    }
    if (widget.gemmaServiceOverride == null) {
      _gemmaService.dispose();
    }
    if (widget.databaseOverride == null) {
      _database.close();
    }
    if (widget.chatDatabaseOverride == null) {
      _chatDatabase.close();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget homeWidget = switch (_stage) {
      _AppStage.loading => const UkweliSplashScreen(),
      _AppStage.starter => ValueListenableBuilder<GemmaState>(
          valueListenable: _gemmaService.state,
          builder: (context, gemma, _) => StarterScreen(
            isGemmaReady: gemma.isReady,
            onContinue: _handleStarterContinue,
          ),
        ),
      _AppStage.gemmaSetup => GemmaSetupScreen(
          gemmaService: _gemmaService,
          preferencesRepository: _preferences,
          onReadyToEnterApp: _handleGemmaReady,
          onBack: () => setState(() => _stage = _AppStage.starter),
        ),
      _AppStage.mainApp => UkweliShell(
          askViewModel: _askViewModel,
          supportViewModel: _supportViewModel,
          factCheckViewModel: _factCheckViewModel,
          libraryViewModel: _libraryViewModel,
          offlineHubViewModel: _offlineHubViewModel,
          ttsService: _ttsService,
          preferencesRepository: _preferences,
          showTourInitially: _shouldShowTour,
          onTourCompleted: _handleTourCompleted,
        ),
    };

    return MaterialApp(
      title: 'Ukweli',
      debugShowCheckedModeBanner: false,
      theme: UkweliTheme.light(),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 360),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final slide = Tween<Offset>(
            begin: const Offset(0.04, 0),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: slide, child: child),
          );
        },
        child: KeyedSubtree(
          key: ValueKey(_stage),
          child: homeWidget,
        ),
      ),
    );
  }
}
