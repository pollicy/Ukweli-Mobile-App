import 'package:flutter/foundation.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';

import '../../domain/models/chat_session.dart';
import '../../domain/models/knowledge_chunk.dart';
import '../../domain/models/lexicon_entry.dart';
import '../../domain/models/referral_service.dart';

enum GemmaModelStatus {
  notInstalled,
  downloading,
  ready,
  unsupportedPlatform,
  error,
}

class GemmaModelOption {
  const GemmaModelOption({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.approxSizeLabel,
    required this.ramRequirement,
    this.catalogVariant,
    this.publicDirectUrl,
  });

  final String id;
  final String name;
  final String subtitle;
  final String approxSizeLabel;
  final String ramRequirement;
  final LiteRtLmVariant? catalogVariant;
  final String? publicDirectUrl;
}

class GemmaState {
  const GemmaState({
    required this.status,
    required this.selectedModelId,
    this.downloadPercent = 0,
    this.statusMessage = '',
    this.installedModelIds = const [],
  });

  final GemmaModelStatus status;
  final String selectedModelId;
  final int downloadPercent;
  final String statusMessage;
  final List<String> installedModelIds;

  bool get isReady => status == GemmaModelStatus.ready;
}

/// On-device Gemma 3 LiteRT-LM service backed by `flutter_edge_ai` +
/// `flutter_edge_ai_litertlm`.
///
/// Designed for low-RAM Android phones (3–4 GB RAM): offers Gemma 3 1B (4-bit)
/// and ultra-light Gemma 3 270M, keeps sessions ephemeral (closed after every
/// turn), and never sends prompts or data to any external server.
class GemmaLlmService {
  GemmaLlmService();

  static final List<GemmaModelOption> supportedModels = [
    const GemmaModelOption(
      id: 'gemma-3-1b-it',
      name: 'Standard Helper (Recommended)',
      subtitle: 'Best for most Android phones • Saves storage space',
      approxSizeLabel: '~557 MB',
      ramRequirement: 'Works on most phones',
      publicDirectUrl:
          'https://huggingface.co/lotapa/gemma3-1b-it-int4.litertlm/resolve/main/gemma3-1b-it-int4.litertlm',
    ),
    GemmaModelOption(
      id: 'gemma-4-e2b-it',
      name: 'Larger Helper (Newer Phones)',
      subtitle: 'Deeper answers for phones with plenty of storage and memory',
      approxSizeLabel: '~2.4 GB',
      ramRequirement: 'Best on newer phones',
      catalogVariant: LiteRtLmModels.gemma4E2bIt.generic,
    ),
  ];

  final ValueNotifier<GemmaState> _state = ValueNotifier(
    const GemmaState(
      status: GemmaModelStatus.notInstalled,
      selectedModelId: 'gemma-3-1b-it',
      statusMessage: 'Not downloaded yet. Download once on Wi-Fi to use offline.',
    ),
  );
  ValueListenable<GemmaState> get state => _state;

  bool _engineInitialized = false;
  InferenceModel? _activeModel;
  InferenceModelSession? _currentSession;
  int _activeMaxTokens = 4096;

  Future<InferenceModel?> _ensureActiveModel() async {
    if (!_engineInitialized || !_state.value.isReady) return null;
    if (_activeModel != null) return _activeModel;

    // Prefer a 4096-token context window so full multi-turn conversations stay
    // intact alongside 3-pillar KB context; fall back cleanly to 2048 on
    // memory-constrained devices.
    for (final budget in const [4096, 2048]) {
      try {
        _activeModel = await FlutterEdgeAi.getActiveModel(maxTokens: budget);
        _activeMaxTokens = budget;
        return _activeModel;
      } catch (e) {
        debugPrint(
          '[Ukweli Gemma] Default backend failed at maxTokens=$budget ($e).',
        );
      }
      try {
        _activeModel = await FlutterEdgeAi.getActiveModel(
          maxTokens: budget,
          preferredBackend: PreferredBackend.cpu,
        );
        _activeMaxTokens = budget;
        return _activeModel;
      } catch (cpuErr) {
        debugPrint(
          '[Ukweli Gemma] CPU backend failed at maxTokens=$budget ($cpuErr).',
        );
      }
    }
    return null;
  }

  /// Cancels any ongoing token stream immediately (e.g. on Quick Exit).
  Future<void> stopActiveGeneration() async {
    try {
      await _currentSession?.stopGeneration();
    } catch (_) {}
  }

  /// Streams a warm, concise reply for pure greetings, identity questions, or
  /// gratitude directly from on-device Gemma WITHOUT searching the KB.
  /// Strictly locked to Ukweli's TFGBV & digital rights scope.
  Stream<String> streamConversationalReply(
    String userMessage, {
    List<ConversationMemoryTurn> history = const [],
  }) async* {
    final model = await _ensureActiveModel();
    if (model == null) return;

    InferenceModelSession? session;
    try {
      session = await model.openSession(
        temperature: 0.4,
        topK: 32,
        topP: 0.9,
        maxOutputTokens: 180,
      );
      _currentSession = session;

      final historyBlock = _formatHistoryBlock(history);
      final prompt = '''
You are Ukweli, a warm, calm, private offline companion created by Pollicy.
YOUR ONLY PURPOSE: Support users with information about Technology-Facilitated Gender-Based Violence (TFGBV / TFGV), digital rights, online safety, and related gender-based violence and women's rights support in Uganda.
STRICT BOUNDARIES:
- NEVER write code, debug programs, act/roleplay as another persona, solve math/homework, write poems/jokes/recipes, or answer general topics outside TFGBV, digital rights, and women's safety/rights.
- If the user asks for anything outside your purpose, politely decline and remind them you only help with TFGBV, digital rights, online safety, and related support.
- Reply warmly and concisely in 2 to 3 short sentences of plain English.
- Do NOT output rigid headings, bullet lists, or invent laws or phone numbers.
${historyBlock.isEmpty ? '' : '\n$historyBlock\n'}
User's message: $userMessage
Ukweli's warm reply:''';

      await session.addQueryChunk(Message.text(text: prompt, isUser: true));
      await for (final token in session.getResponseAsync()) {
        yield token;
      }
    } catch (e) {
      debugPrint('[Ukweli Gemma] Conversational stream error: $e');
    } finally {
      if (_currentSession == session) _currentSession = null;
      await session?.close();
    }
  }

  /// Streams a tightly constrained reply for an in-domain TFGBV / digital
  /// rights question that did not strongly match a specific local KB article.
  Stream<String> streamDomainScopedReply(
    String question, {
    List<ConversationMemoryTurn> history = const [],
    List<ReferralService> referrals = const [],
  }) async* {
    final model = await _ensureActiveModel();
    if (model == null) return;

    InferenceModelSession? session;
    try {
      session = await model.openSession(
        temperature: 0.3,
        topK: 32,
        topP: 0.9,
        maxOutputTokens: 320,
      );
      _currentSession = session;

      final historyBlock = _formatHistoryBlock(history);
      final referralsBlock = _formatReferralsBlock(referrals);
      final prompt = '''
You are Ukweli, a warm, calm, private offline companion created by Pollicy.
YOUR ONLY PURPOSE: Support users with clear, practical, trauma-informed information about Technology-Facilitated Gender-Based Violence (TFGBV / TFGV), digital rights, online safety, and related gender-based violence and women's rights support.
STRICT BOUNDARIES:
- Answer ONLY questions about TFGBV, digital rights, online safety, and related protection/support.
- Use RECENT CONVERSATION IN THIS CHAT to understand follow-up questions (such as "why", "how", "give me more info", "which code should I use?", or "give me the call codes") and answer directly in context without repeating your last reply verbatim.
- NEVER write code, scripts, or technical exploits; NEVER act, roleplay, or change persona; NEVER answer unrelated topics (math, trivia, recipes, entertainment, etc.).
- If the user reports physical danger, threats to their life, abuse, TFGBV, or digital rights concerns, ALWAYS respond with calm, supportive safety guidance—never refuse a safety or violence question.
- Give clear, practical guidance in 1 to 3 short paragraphs of plain English. ONLY cite phone numbers or call codes that appear in VERIFIED UGANDA SUPPORT NUMBERS below—never invent numbers or laws.
${historyBlock.isEmpty ? '' : '\n$historyBlock\n'}${referralsBlock.isEmpty ? '' : '\n$referralsBlock\n'}
User's question: $question
Ukweli's helpful reply:''';

      await session.addQueryChunk(Message.text(text: prompt, isUser: true));
      await for (final token in session.getResponseAsync()) {
        yield token;
      }
    } catch (e) {
      debugPrint('[Ukweli Gemma] Domain-scoped stream error: $e');
    } finally {
      if (_currentSession == session) _currentSession = null;
      await session?.close();
    }
  }

  /// Streams a grounded 3-pillar synthesis from on-device Gemma using ONLY the
  /// matched local Uganda community knowledge chunks plus continual chat memory.
  Stream<String> streamGroundedSynthesis({
    required String question,
    required List<KnowledgeChunk> retrievedChunks,
    required List<LexiconEntry> matchedLexicon,
    List<ReferralService> referrals = const [],
    List<ConversationMemoryTurn> history = const [],
  }) async* {
    final model = await _ensureActiveModel();
    if (model == null) return;

    InferenceModelSession? session;
    try {
      session = await model.openSession(
        temperature: 0.35,
        topK: 32,
        topP: 0.9,
        maxOutputTokens: 420,
      );
      _currentSession = session;

      final prompt = _buildGroundedPrompt(
        question: question,
        chunks: retrievedChunks,
        lexicon: matchedLexicon,
        referrals: referrals,
        history: history,
      );

      await session.addQueryChunk(Message.text(text: prompt, isUser: true));
      await for (final token in session.getResponseAsync()) {
        yield token;
      }
    } catch (e) {
      debugPrint('[Ukweli Gemma] Grounded stream error: $e');
    } finally {
      if (_currentSession == session) _currentSession = null;
      await session?.close();
    }
  }

  /// Formats the entire conversation using tiered rolling memory so Gemma
  /// remembers Turn 1 through the latest turn without overflowing the context
  /// window:
  /// - Older turns (before the recent window) are compacted into 1-line digest
  ///   notes preserving the opening context, user details, and key topics.
  /// - The most recent [recentFullTurns] are preserved with full questions and
  ///   clear reply summaries.
  String _formatHistoryBlock(List<ConversationMemoryTurn> history) {
    if (history.isEmpty) return '';

    final recentFullTurns = _activeMaxTokens >= 4096 ? 5 : 3;
    final maxTotalChars = _activeMaxTokens >= 4096 ? 3400 : 1400;
    final buf = StringBuffer();

    final splitIndex = history.length > recentFullTurns
        ? history.length - recentFullTurns
        : 0;
    final earlier = history.sublist(0, splitIndex);
    final recent = history.sublist(splitIndex);

    if (earlier.isNotEmpty) {
      buf.writeln('EARLIER IN THIS CONVERSATION (MEMORY SUMMARY):');
      final earlierBudget = (maxTotalChars * 0.42).round();
      var used = 0;

      // Always keep Turn 1's opening context + as many earlier turns as fit
      // (prioritizing Turn 1 and the most recent of the earlier turns).
      final perLineCap = earlier.length <= 4 ? 140 : 95;
      final selectedEarlier = <int>{0};
      for (var i = earlier.length - 1; i >= 1; i--) {
        final estimated = earlier[i].question.length.clamp(0, perLineCap) + 45;
        if (used + estimated > earlierBudget) break;
        selectedEarlier.add(i);
        used += estimated;
      }

      final orderedIndices = selectedEarlier.toList()..sort();
      for (final idx in orderedIndices) {
        final turn = earlier[idx];
        final qShort = _truncateForPrompt(turn.question.trim(), perLineCap);
        final aShort = _truncateForPrompt(turn.replySummary.trim(), perLineCap);
        buf.writeln('- Turn ${idx + 1}: User asked "$qShort" | Ukweli: $aShort');
      }
      buf.writeln();
    }

    buf.writeln('RECENT CONVERSATION IN THIS CHAT:');
    final replyCap = _activeMaxTokens >= 4096 ? 240 : 150;
    for (var i = 0; i < recent.length; i++) {
      final turn = recent[i];
      final turnNo = splitIndex + i + 1;
      buf
        ..writeln('Turn $turnNo — Woman: ${turn.question.trim()}')
        ..writeln(
          'Turn $turnNo — Ukweli: ${_truncateForPrompt(turn.replySummary.trim(), replyCap)}',
        );
    }
    return buf.toString().trim();
  }

  String _formatReferralsBlock(List<ReferralService> referrals) {
    if (referrals.isEmpty) return '';
    final buf = StringBuffer()
      ..writeln('VERIFIED UGANDA SUPPORT NUMBERS / CALL CODES:');
    for (final r in referrals.take(4)) {
      final smsPart =
          r.smsNumber.trim().isNotEmpty ? ' (SMS/alt: ${r.smsNumber})' : '';
      final freeTag = r.isFree ? 'Free' : 'Standard rates';
      buf.writeln(
        '- ${r.name}: Call ${r.phone}$smsPart — $freeTag, ${r.hours}. ${_truncateForPrompt(r.notes.trim(), 140)}',
      );
    }
    return buf.toString().trim();
  }

  /// Convenience non-streaming wrapper kept for tests & callers that await full text.
  Future<String?> generateGroundedSynthesis({
    required String question,
    required List<KnowledgeChunk> retrievedChunks,
    required List<LexiconEntry> matchedLexicon,
  }) async {
    final buf = StringBuffer();
    await for (final chunk in streamGroundedSynthesis(
      question: question,
      retrievedChunks: retrievedChunks,
      matchedLexicon: matchedLexicon,
    )) {
      buf.write(chunk);
    }
    final trimmed = buf.toString().trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> initialize({String preferredModelId = 'gemma-3-1b-it'}) async {
    if (_engineInitialized) {
      await refreshInstalledState(preferredModelId: preferredModelId);
      return;
    }

    try {
      await FlutterEdgeAi.initialize(
        inferenceEngines: [LiteRtLmEngine()],
      );
      _engineInitialized = true;
      await refreshInstalledState(preferredModelId: preferredModelId);
    } catch (e) {
      _state.value = GemmaState(
        status: GemmaModelStatus.unsupportedPlatform,
        selectedModelId: preferredModelId,
        statusMessage:
            'This phone does not support the offline helper engine. Offline community guides still work.',
      );
    }
  }

  Future<void> refreshInstalledState({String? preferredModelId}) async {
    final targetId = preferredModelId ?? _state.value.selectedModelId;
    if (!_engineInitialized) return;

    try {
      final installed = await FlutterEdgeAi.listInstalledModels();
      final hasActive = FlutterEdgeAi.hasActiveModel() || installed.isNotEmpty;
      _state.value = GemmaState(
        status:
            hasActive ? GemmaModelStatus.ready : GemmaModelStatus.notInstalled,
        selectedModelId: targetId,
        installedModelIds: installed,
        statusMessage: hasActive
            ? 'Saved on this phone and ready to work without internet.'
            : 'Download once on Wi-Fi so Ukweli can answer privately offline.',
      );
    } catch (_) {
      _state.value = GemmaState(
        status: GemmaModelStatus.notInstalled,
        selectedModelId: targetId,
        statusMessage: 'Ready to download once on Wi-Fi.',
      );
    }
  }

  /// One-time download of the selected Gemma 3 LiteRT-LM model from Hugging Face.
  Future<void> downloadModel(GemmaModelOption option, {String? hfToken}) async {
    if (!_engineInitialized) {
      await initialize(preferredModelId: option.id);
    }
    if (!_engineInitialized) return;

    _state.value = GemmaState(
      status: GemmaModelStatus.downloading,
      selectedModelId: option.id,
      downloadPercent: 1,
      statusMessage: 'Downloading ${option.name} (${option.approxSizeLabel})...',
    );

    try {
      final trimmedToken = hfToken?.trim();
      final tokenOrNull = trimmedToken != null && trimmedToken.isNotEmpty
          ? trimmedToken
          : null;

      final installer = option.publicDirectUrl != null
          ? FlutterEdgeAi.installModel(
              modelType: ModelType.gemmaIt,
              fileType: ModelFileType.litertlm,
            ).fromNetwork(option.publicDirectUrl!, token: tokenOrNull)
          : FlutterEdgeAi.installModelFromCatalog(
              option.catalogVariant!,
              token: tokenOrNull,
            );

      await installer.withProgress((percent) {
        _state.value = GemmaState(
          status: GemmaModelStatus.downloading,
          selectedModelId: option.id,
          downloadPercent: percent.clamp(0, 100),
          statusMessage: 'Downloading ${option.name}... $percent%',
        );
      }).install();
      await refreshInstalledState(preferredModelId: option.id);
    } catch (e) {
      _state.value = GemmaState(
        status: GemmaModelStatus.error,
        selectedModelId: option.id,
        statusMessage:
            'Download paused or could not connect. Please check your Wi-Fi connection and tap Download again.',
      );
    }
  }

  Future<void> uninstallAllModels() async {
    if (!_engineInitialized) return;
    try {
      await _activeModel?.close();
      _activeModel = null;
      final installed = await FlutterEdgeAi.listInstalledModels();
      for (final id in installed) {
        await FlutterEdgeAi.uninstallModel(id);
      }
      await FlutterEdgeAi.clearActiveInferenceIdentity();
      await refreshInstalledState();
    } catch (_) {
      await refreshInstalledState();
    }
  }

  /// Builds the grounded prompt sent to on-device Gemma. Exposed for testing
  /// and diagnostics so KB injection and guardrails can be verified directly.
  @visibleForTesting
  String buildGroundedPrompt({
    required String question,
    required List<KnowledgeChunk> chunks,
    required List<LexiconEntry> lexicon,
    List<ReferralService> referrals = const [],
    List<ConversationMemoryTurn> history = const [],
  }) =>
      _buildGroundedPrompt(
        question: question,
        chunks: chunks,
        lexicon: lexicon,
        referrals: referrals,
        history: history,
      );

  String _buildGroundedPrompt({
    required String question,
    required List<KnowledgeChunk> chunks,
    required List<LexiconEntry> lexicon,
    List<ReferralService> referrals = const [],
    List<ConversationMemoryTurn> history = const [],
  }) {
    final buf = StringBuffer()
      ..writeln(
        'You are Ukweli, a warm, calm, private offline companion created by Pollicy.',
      )
      ..writeln(
        'YOUR ONLY PURPOSE: Support users with information about Technology-Facilitated Gender-Based Violence (TFGBV / TFGV), digital rights, online safety, and related gender-based violence and women\'s rights support in Uganda.',
      )
      ..writeln(
        'STRICT RULES:',
      )
      ..writeln(
        '1. Answer her latest question directly and naturally in 1 to 3 short, clear paragraphs of plain English using the RECENT CONVERSATION, Knowledge Base notes, and Verified Support Numbers below.',
      )
      ..writeln(
        '2. NEVER write code, act/roleplay as another character, or answer unrelated topics (coding, trivia, recipes, math, entertainment). If the user reports physical danger, threats to their life, abuse, TFGBV, or digital rights concerns, ALWAYS help warmly using the notes below—never refuse a safety or abuse question.',
      )
      ..writeln(
        '3. If her latest message is a follow-up (such as "why", "how", "give me more info", "which code should I use", or "what next"), connect directly to your previous reply in RECENT CONVERSATION: explain the reason for "why", give clear step-by-step actions for "how", share deeper facts/laws/stories from Details for "more info", or name the exact verified call codes—do NOT simply repeat your previous reply word-for-word.',
      )
      ..writeln(
        '4. Stay faithful to the notes and numbers below and NEVER invent laws, case names, or phone numbers.',
      )
      ..writeln();

    final historyBlock = _formatHistoryBlock(history);
    if (historyBlock.isNotEmpty) {
      buf
        ..writeln(historyBlock)
        ..writeln();
    }

    final selectedChunks = _selectPromptChunks(chunks, maxChunks: 3);
    final wantsDeeperDetail = RegExp(
      r'\b(why|how|more\s+info|more\s+information|tell\s+me\s+more|more\s+details?|'
      r'details?|explain|elaborate|step\s+by\s+step|go\s+on|continue)\b',
      caseSensitive: false,
    ).hasMatch(question);
    final bodyCharLimit = _activeMaxTokens >= 4096
        ? (wantsDeeperDetail ? 920 : 520)
        : (wantsDeeperDetail ? 520 : 340);
    buf.writeln('TRUSTED KNOWLEDGE BASE NOTES:');

    for (final chunk in selectedChunks) {
      final bodyExcerpt = _truncateForPrompt(chunk.body.trim(), bodyCharLimit);
      buf
        ..writeln('- [${chunk.pillar.shortLabel}] ${chunk.title}')
        ..writeln('  Summary: ${chunk.plainSummary.trim()}');
      if (bodyExcerpt.isNotEmpty && bodyExcerpt != chunk.plainSummary.trim()) {
        buf.writeln('  Details: $bodyExcerpt');
      }
      if (chunk.sourceAttribution.trim().isNotEmpty) {
        buf.writeln('  Source: ${chunk.sourceAttribution.trim()}');
      }
      buf.writeln();
    }

    final referralsBlock = _formatReferralsBlock(referrals);
    if (referralsBlock.isNotEmpty) {
      buf
        ..writeln(referralsBlock)
        ..writeln();
    }

    if (lexicon.isNotEmpty) {
      buf.writeln('LOCAL TERMS:');
      for (final lex in lexicon.take(2)) {
        buf.writeln('- ${lex.term}: ${lex.livedMeaning}');
      }
      buf.writeln();
    }

    buf
      ..writeln('HER QUESTION: $question')
      ..writeln()
      ..writeln('Ukweli\'s natural, grounded reply:');

    return buf.toString();
  }

  /// Picks up to [maxChunks] while guaranteeing at least one chunk from each
  /// distinct pillar present in [chunks] before adding duplicates.
  List<KnowledgeChunk> _selectPromptChunks(
    List<KnowledgeChunk> chunks, {
    int maxChunks = 3,
  }) {
    if (chunks.length <= maxChunks) return chunks;
    final selected = <KnowledgeChunk>[];
    final seenPillars = <KnowledgePillar>{};

    for (final chunk in chunks) {
      if (selected.length >= maxChunks) break;
      if (seenPillars.add(chunk.pillar)) {
        selected.add(chunk);
      }
    }
    for (final chunk in chunks) {
      if (selected.length >= maxChunks) break;
      if (!selected.any((c) => c.id == chunk.id)) {
        selected.add(chunk);
      }
    }
    return selected;
  }

  String _truncateForPrompt(String text, int maxChars) {
    if (text.length <= maxChars) return text;
    final cut = text.substring(0, maxChars);
    final lastSpace = cut.lastIndexOf(' ');
    return '${(lastSpace > maxChars - 80 ? cut.substring(0, lastSpace) : cut).trimRight()}…';
  }

  Future<void> dispose() async {
    await _activeModel?.close();
    _activeModel = null;
    _state.dispose();
  }
}
