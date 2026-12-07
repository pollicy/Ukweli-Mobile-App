import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ukweli/app.dart';
import 'package:ukweli/data/services/gemma_llm_service.dart';
import 'package:ukweli/data/services/local_chat_database.dart';
import 'package:ukweli/data/services/local_kb_database.dart';
import 'package:ukweli/data/services/offline_stt_service.dart';
import 'package:ukweli/data/services/tiny_voca_tts_service.dart';
import 'package:ukweli/domain/models/chat_session.dart';
import 'package:ukweli/domain/models/grounded_answer.dart';
import 'package:ukweli/domain/models/kb_sync_models.dart';
import 'package:ukweli/domain/models/knowledge_chunk.dart';
import 'package:ukweli/domain/models/lexicon_entry.dart';
import 'package:ukweli/domain/models/referral_service.dart';
import 'package:ukweli/ui/core/widgets/ukweli_markdown_text.dart';

class _InMemoryChatDatabase extends LocalChatDatabase {
  final Map<String, ChatSession> _sessions = {};
  final Map<String, List<GroundedAnswer>> _turns = {};

  @override
  Future<List<ChatSession>> listSessions() async =>
      _sessions.values.toList(growable: false);

  @override
  Future<List<GroundedAnswer>> getTurns(String sessionId) async =>
      List<GroundedAnswer>.from(_turns[sessionId] ?? const []);

  @override
  Future<void> upsertSessionWithTurn({
    required ChatSession session,
    required int turnIndex,
    required GroundedAnswer turn,
  }) async {
    _sessions[session.id] = session;
    final list = _turns.putIfAbsent(session.id, () => []);
    list.add(turn);
  }

  @override
  Future<void> deleteSession(String sessionId) async {
    _sessions.remove(sessionId);
    _turns.remove(sessionId);
  }

  @override
  Future<void> deleteAllSessions() async {
    _sessions.clear();
    _turns.clear();
  }

  @override
  Future<void> close() async {}
}

class _InMemoryKbDatabase extends LocalKbDatabase {
  _InMemoryKbDatabase(this._pack);

  final KnowledgePack _pack;

  @override
  Future<KbStats> getStats() async => KbStats(
        packVersion: _pack.packVersion,
        publishedAt: _pack.publishedAt,
        lawCount: _pack.chunks
            .where((c) => c.pillar == KnowledgePillar.statutoryLaw)
            .length,
        customaryCount: _pack.chunks
            .where((c) => c.pillar == KnowledgePillar.customaryPractice)
            .length,
        storyCount: _pack.chunks
            .where((c) => c.pillar == KnowledgePillar.womensStory)
            .length,
        lexiconCount: _pack.lexicon.length,
        referralCount: _pack.referrals.length,
      );

  @override
  Future<List<KnowledgeChunk>> getAllChunks({KnowledgePillar? pillar}) async =>
      pillar == null
          ? _pack.chunks
          : _pack.chunks.where((c) => c.pillar == pillar).toList();

  @override
  Future<List<KnowledgeChunk>> searchChunksFts(
    List<String> terms, {
    int limit = 18,
  }) async =>
      _pack.chunks;

  @override
  Future<List<LexiconEntry>> getAllLexicon() async => _pack.lexicon;

  @override
  Future<List<ReferralService>> getAllReferrals({
    ReferralCategory? category,
    String? searchQuery,
  }) async =>
      category == null
          ? _pack.referrals
          : _pack.referrals.where((r) => r.category == category).toList();

  @override
  Future<void> close() async {}
}

class _FakeTtsService extends TinyVocaTtsService {
  final ValueNotifier<TtsPlaybackState> _fakeState = ValueNotifier(
    const TtsPlaybackState(status: TtsStatus.idle),
  );

  @override
  ValueListenable<TtsPlaybackState> get state => _fakeState;

  @override
  Future<void> speak({
    required String itemId,
    required String text,
    String voiceId = 'F2',
    double speed = 0.96,
  }) async {
    _fakeState.value = TtsPlaybackState(
      status: TtsStatus.speaking,
      activeItemId: itemId,
      voiceId: voiceId,
    );
  }

  @override
  Future<void> stop() async {
    _fakeState.value = const TtsPlaybackState(status: TtsStatus.idle);
  }

  @override
  Future<void> dispose() async {
    _fakeState.dispose();
  }
}

class _FakeSttService implements SpeechToTextService {
  final ValueNotifier<SttState> _fakeState = ValueNotifier(
    const SttState(
      modelStatus: SttModelStatus.notInstalled,
      listeningState: SttListeningState.idle,
      statusMessage: 'Test STT idle',
    ),
  );

  @override
  ValueListenable<SttState> get state => _fakeState;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> downloadEnglishModel() async {}

  @override
  Future<void> uninstallModel() async {}

  @override
  Future<bool> startListening() async => false;

  @override
  Future<String?> stopAndTranscribe() async => null;

  @override
  Future<void> cancelRecording() async {}

  @override
  Future<void> dispose() async => _fakeState.dispose();
}

class _FakeGemmaService extends GemmaLlmService {
  _FakeGemmaService({bool initiallyReady = false})
      : _fakeState = ValueNotifier(
          GemmaState(
            status: initiallyReady
                ? GemmaModelStatus.ready
                : GemmaModelStatus.notInstalled,
            selectedModelId: 'gemma-3-1b-it',
            statusMessage:
                initiallyReady ? 'Gemma 3 is ready.' : 'Not downloaded yet.',
          ),
        );

  final ValueNotifier<GemmaState> _fakeState;

  @override
  ValueListenable<GemmaState> get state => _fakeState;

  @override
  Future<void> initialize({String preferredModelId = 'gemma-3-1b-it'}) async {}

  @override
  Future<void> downloadModel(GemmaModelOption option, {String? hfToken}) async {
    _fakeState.value = GemmaState(
      status: GemmaModelStatus.ready,
      selectedModelId: option.id,
      downloadPercent: 100,
      statusMessage: 'Gemma 3 is ready.',
    );
  }

  @override
  Future<String?> generateGroundedSynthesis({
    required String question,
    required List<KnowledgeChunk> retrievedChunks,
    required List<LexiconEntry> matchedLexicon,
  }) async =>
      null;

  @override
  Future<void> dispose() async {
    _fakeState.dispose();
  }
}

void main() {
  testWidgets('Ask starter renders 3-pillar answer and Quick Exit wipes state',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final seedRaw = File('assets/kb/ukweli_seed_kb.json').readAsStringSync();
    final pack = KnowledgePack.fromJson(
      jsonDecode(seedRaw) as Map<String, dynamic>,
    );
    final db = _InMemoryKbDatabase(pack);

    // Use a realistic portrait phone viewport (Pixel 7 logical 390x844).
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      UkweliApp(
        databaseOverride: db,
        chatDatabaseOverride: _InMemoryChatDatabase(),
        ttsServiceOverride: _FakeTtsService(),
        sttServiceOverride: _FakeSttService(),
        gemmaServiceOverride: _FakeGemmaService(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Starter screen appears first on fresh launch with all features explained
    expect(find.text('Ukweli'), findsOneWidget);
    expect(find.text('No woman walks alone.'), findsOneWidget);
    expect(find.text('Private Offline Ask Chat & Voice'), findsOneWidget);
    expect(find.text('Fact-Check Viral Claims (Online)'), findsOneWidget);
    expect(find.text('Community Stories Circle (Online)'), findsOneWidget);

    // 2. Tap "Get Started — Set Up Offline" -> mandatory setup with Wi-Fi caveat
    await tester.tap(find.text('Get Started — Set Up Offline'));
    await tester.pumpAndSettle();
    expect(find.text('Offline Setup'), findsOneWidget);
    expect(find.text('Wi-Fi strongly recommended'), findsOneWidget);

    // Download offline helper (simulated) and enter Ukweli
    await tester.tap(find.text('Download ~557 MB Now'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start Using Ukweli'));
    await tester.pumpAndSettle();

    // 3. Interactive Spotlight Tour highlights Ask (+ Fact-Check add-on) -> Support -> Library -> Community
    expect(find.text('1 of 11'), findsOneWidget);
    expect(find.text('Speak Privately Without Internet'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('2 of 11'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    // Step 4 spotlights the floating Fact-Check button above the nav bar
    expect(find.text('4 of 11'), findsOneWidget);
    expect(find.text('Fact-Check Viral Claims (Online)'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    // Step 6 jumps to Support page spotlight
    expect(find.text('6 of 11'), findsOneWidget);
    expect(find.text('Fast Free Help in an Emergency'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    // Step 8 jumps to Library page spotlight
    expect(find.text('8 of 11'), findsOneWidget);
    expect(find.text('Read Guides & Local Words'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    // Step 10 jumps to Community page spotlight
    expect(find.text('10 of 11'), findsOneWidget);
    expect(find.text('Online Community Stories Circle'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('11 of 11'), findsOneWidget);
    expect(find.text('Create an Account or Sign In'), findsOneWidget);

    // Finish tour cleanly back into main Ask screen
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('What is weighing on you today?'), findsOneWidget);

    // Scroll the Ask landing ListView to the bride-price starter prompt
    final starter = find.textContaining('bride price was paid');
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await tester.pumpAndSettle();
    expect(starter, findsOneWidget);
    await tester.tap(starter);
    await tester.pumpAndSettle();

    // Verify all 3 equal pillars rendered and saved into Past Chats (1)
    expect(find.text('Ugandan Law'), findsAtLeastNWidgets(1));
    expect(find.text('Customary Reality'), findsAtLeastNWidgets(1));
    expect(find.text("Women's Stories"), findsAtLeastNWidgets(1));
    expect(find.text('Chats (1)'), findsOneWidget);

    // Open Past Chats sheet and delete the saved chat
    await tester.tap(find.text('Chats (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Past Chats'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete chat'));
    await tester.pumpAndSettle();
    expect(find.text('No saved chats yet. Your conversations will appear here privately on your phone.'), findsOneWidget);
    await tester.tap(find.text('New chat'));
    await tester.pumpAndSettle();

    // Tap Quick Exit and confirm landing is calm
    await tester.tap(find.text('Quick Exit'));
    await tester.pumpAndSettle();
    expect(find.text('What is weighing on you today?'), findsOneWidget);

    // Tap Fact-Check pill right on Ask to open the focused online Fact-Check Tool route
    await tester.tap(find.text('Fact-Check'));
    await tester.pumpAndSettle();
    expect(find.text('Fact-Check Tool'), findsOneWidget);
    expect(find.text('Verify a Rumour or Claim'), findsOneWidget);
    expect(find.text('Kiswahili'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Switch to Support tab and confirm offline Ugandan helplines are present
    await tester.tap(find.text('Support'));
    await tester.pumpAndSettle();
    expect(find.text('Trusted Support in Uganda'), findsOneWidget);
    expect(find.text('Sauti 116 National Helpline'), findsOneWidget);

    // Switch to Library tab and confirm clean 2-tab offline layout
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(find.text('Community Knowledge'), findsOneWidget);

    // Switch to dedicated top-level Community page (UI-only online preview, no inline login card)
    await tester.tap(find.text('Community'));
    await tester.pumpAndSettle();
    expect(find.text('Requires Internet'), findsOneWidget);
    expect(find.text('Community Circle'), findsOneWidget);
    expect(find.text('Sign in to join the circle'), findsNothing);

    // Tap Account icon in the top nav bar to open the UI-only Create Account / Sign In sheet
    await tester.tap(find.byTooltip('Account — Sign in or create account'));
    await tester.pumpAndSettle();
    expect(find.text('Community Account'), findsOneWidget);
    expect(find.text('Create Anonymous Account'), findsOneWidget);
  });

  testWidgets('UkweliMarkdownText renders headings, bold, lists, quotes, and strips syntax for TTS', (WidgetTester tester) async {
    const sampleMd = '''
### Immediate Safety Steps

You have **clear legal protection** under *Uganda law*.

- Call `116` for free 24/7 support
- Save **uncropped screenshots**

1. Move to a safe place
2. Ask Police CFPU for `PF3`

> Your safety always comes first.
''';

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: UkweliMarkdownText(sampleMd),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Immediate Safety Steps', findRichText: true), findsOneWidget);
    expect(find.textContaining('clear legal protection', findRichText: true), findsOneWidget);
    expect(find.text('116'), findsOneWidget);
    expect(find.text('1.'), findsOneWidget);
    expect(find.text('2.'), findsOneWidget);
    expect(find.textContaining('**', findRichText: true), findsNothing);

    final spoken = UkweliMarkdownText.toPlainText(sampleMd);
    expect(spoken, isNot(contains('**')));
    expect(spoken, isNot(contains('###')));
    expect(spoken, contains('clear legal protection'));
  });

  testWidgets('UkweliMarkdownText turns bare URLs into clean clickable link pills', (WidgetTester tester) async {
    String? tappedUrl;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: UkweliMarkdownText(
              'Confirmed by https://www.monitor.co.ug/uganda/news/report-123.',
              onTapLink: (url) => tappedUrl = url,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('monitor.co.ug'), findsOneWidget);
    await tester.tap(find.text('monitor.co.ug'));
    await tester.pumpAndSettle();
    expect(tappedUrl, 'https://www.monitor.co.ug/uganda/news/report-123');
  });

  testWidgets('returning users see branded Ukweli splash ("created by Pollicy") before opening home page', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'has_completed_onboarding': true,
    });
    final seedRaw = File('assets/kb/ukweli_seed_kb.json').readAsStringSync();
    final pack = KnowledgePack.fromJson(
      jsonDecode(seedRaw) as Map<String, dynamic>,
    );

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      UkweliApp(
        databaseOverride: _InMemoryKbDatabase(pack),
        chatDatabaseOverride: _InMemoryChatDatabase(),
        ttsServiceOverride: _FakeTtsService(),
        sttServiceOverride: _FakeSttService(),
        gemmaServiceOverride: _FakeGemmaService(initiallyReady: true),
        returningSplashDuration: const Duration(milliseconds: 500),
      ),
    );

    // Branded start screen displays immediately on app launch
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('Ukweli'), findsOneWidget);
    expect(find.text('created by Pollicy'), findsOneWidget);

    // After the brief branded splash, smoothly opens the Ask home page
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.text('What is weighing on you today?'), findsOneWidget);
  });
}

