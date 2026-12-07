import '../../data/repositories/knowledge_repository.dart';
import '../../data/services/gemma_llm_service.dart';
import '../models/chat_session.dart';
import '../models/grounded_answer.dart';
import '../models/knowledge_chunk.dart';
import '../models/referral_service.dart';
import 'ukweli_scope_guard.dart';

/// Orchestrates Ukweli's end-to-end offline question-answering pipeline:
/// 1. Enforces strict domain guardrails (blocks coding, acting/roleplay,
///    jailbreaks, and unrelated general requests BEFORE calling the LLM).
/// 2. Answers pure greetings, identity questions, and gratitude warmly.
/// 3. For TFGBV / digital rights & community-rights questions, runs
///    lexicon-expanded, 3-pillar balanced SQLite FTS5 retrieval and streams
///    Gemma's grounded synthesis token-by-token (falling back gracefully if
///    the model isn't loaded).
/// 4. Default-denies any non-KB question that is not clearly within Ukweli's
///    TFGBV / digital rights / protection scope.
class AskUkweliUseCase {
  AskUkweliUseCase({
    required this._knowledgeRepository,
    required this._gemmaService,
  });

  final KnowledgeRepository _knowledgeRepository;
  final GemmaLlmService _gemmaService;

  /// Cancels any active streaming generation cleanly.
  Future<void> stopStreaming() => _gemmaService.stopActiveGeneration();

  /// Executes a question with live token streaming via [onToken] and continual
  /// multi-turn [history] memory from the current chat.
  Future<GroundedAnswer> executeStreaming(
    String rawQuestion, {
    List<ConversationMemoryTurn> history = const [],
    required void Function(String accumulatedText) onToken,
  }) async {
    final question = rawQuestion.trim();

    // 1. Hard domain boundary — block coding, acting/roleplay, prompt
    //    injection, and other explicitly out-of-scope tasks BEFORE touching
    //    the knowledge base or on-device Gemma.
    if (UkweliScopeGuard.isExplicitlyOutOfScope(question)) {
      return _buildOutOfScopeRefusal(question, onToken: onToken);
    }

    final safeHistory = _filterInScopeHistory(history);

    // 2. Pure greeting / identity / thank-you — skip DB search entirely.
    if (UkweliScopeGuard.isPureGreetingOrIdentity(question)) {
      return _answerConversationally(
        question,
        history: safeHistory,
        onToken: onToken,
      );
    }

    // 3. Check local knowledge base relevance.
    final hasInDomainHistory = _hasInDomainHistory(safeHistory);
    final isFollowUp = safeHistory.isNotEmpty &&
        _looksLikeTopicFollowUp(
          question,
          hasActiveInDomainHistory: hasInDomainHistory,
        );
    final isCrisis = UkweliScopeGuard.isEmergencyOrCrisis(question) ||
        (isFollowUp && _historyHasCrisis(safeHistory));
    var retrieval = await _knowledgeRepository.retrieveForQuestion(question);

    // 3a. Continual multi-turn follow-up awareness: when the user is
    //     continuing an ongoing in-scope conversation (e.g. "give me the call
    //     codes" -> "which code should I use" or "What if my father refuses to
    //     listen?") and did not already hit a strong standalone new topic,
    //     enrich retrieval with the recent in-scope conversation context so
    //     the topic and relevant referrals stay intact across multiple turns.
    if (isFollowUp &&
        (!retrieval.hasStrongMatch ||
            question.split(RegExp(r'\s+')).length <= 8 ||
            (question.split(RegExp(r'\s+')).length <= 12 &&
                retrieval.topScore < 20.0))) {
      final contextualQuery = _buildContextualQuery(safeHistory, question);
      final enriched =
          await _knowledgeRepository.retrieveForQuestion(contextualQuery);
      if (enriched.hasStrongMatch && enriched.topScore > retrieval.topScore) {
        retrieval = enriched;
      }
    }

    // 3b. If the user expresses immediate physical danger / life-threatening
    //     violence (directly or as a follow-up to a crisis turn) and retrieval
    //     still didn't strongly match, expand to Uganda emergency violence,
    //     police CFPU, and protection-order guidance.
    if (!retrieval.hasStrongMatch && isCrisis) {
      retrieval = await _knowledgeRepository.retrieveForQuestion(
        '$question domestic violence beating abuse danger police cfpu protection order emergency',
      );
    }

    // 4. If no strong KB match, apply default-deny: ONLY answer if the
    //    question is clearly within TFGBV / digital rights / protection scope
    //    (or a direct follow-up inside an active in-domain chat). Everything
    //    else is politely refused without invoking Gemma.
    if (!retrieval.hasStrongMatch) {
      final isFollowUpToInDomain = hasInDomainHistory && isFollowUp;

      if (UkweliScopeGuard.isInDomain(question) || isFollowUpToInDomain) {
        return _answerInDomainWithoutKbMatch(
          question,
          history: safeHistory,
          onToken: onToken,
        );
      }

      return _buildOutOfScopeRefusal(question, onToken: onToken);
    }

    // 5. Strong KB match — stream an adaptive, grounded reply from Gemma using
    //    pillar-balanced chunks (so Law, Customary Reality, and Women's Stories
    //    are all represented) plus verified Uganda referral call codes/numbers.
    final lawPrimary =
        retrieval.lawChunks.isNotEmpty ? retrieval.lawChunks.first : null;
    final customaryPrimary = retrieval.customaryChunks.isNotEmpty
        ? retrieval.customaryChunks.first
        : null;
    final storyPrimary =
        retrieval.storyChunks.isNotEmpty ? retrieval.storyChunks.first : null;

    final buffer = StringBuffer();
    await for (final token in _gemmaService.streamGroundedSynthesis(
      question: question,
      retrievedChunks: retrieval.pillarBalancedChunks,
      matchedLexicon: retrieval.matchedLexicon,
      referrals: retrieval.suggestedReferrals,
      history: safeHistory,
    )) {
      buffer.write(token);
      onToken(_stripHeadingsForLivePreview(buffer.toString()));
    }

    final gemmaRaw = _stripHeadingsForLivePreview(buffer.toString()).trim();
    if (gemmaRaw.isNotEmpty) {
      return GroundedAnswer(
        id: 'ans_${DateTime.now().microsecondsSinceEpoch}',
        question: question,
        empathyOpening: '',
        conversationalBody: gemmaRaw,
        lawSummary: lawPrimary?.plainSummary ?? '',
        customarySummary: customaryPrimary?.plainSummary ?? '',
        storySummary: storyPrimary?.plainSummary ?? '',
        practicalNextSteps: _buildContextualNextSteps(
          question,
          lawPrimary,
          customaryPrimary,
        ),
        citedChunks: retrieval.allChunks,
        matchedLexicon: retrieval.matchedLexicon,
        suggestedReferrals: retrieval.suggestedReferrals,
        engineSource: AnswerEngineSource.gemmaOnDevice,
        createdAt: DateTime.now(),
      );
    }

    // Offline fallback when Gemma isn't loaded: compose a natural, adaptive
    // answer tailored to what the user specifically asked (never a rigid dump).
    final adaptiveBody = _composeAdaptiveFallback(
      question: question,
      law: lawPrimary,
      customary: customaryPrimary,
      story: storyPrimary,
      referrals: retrieval.suggestedReferrals,
      nextSteps: _buildContextualNextSteps(
        isFollowUp ? _buildContextualQuery(safeHistory, question) : question,
        lawPrimary,
        customaryPrimary,
      ),
    );
    onToken(adaptiveBody);

    return GroundedAnswer(
      id: 'ans_${DateTime.now().microsecondsSinceEpoch}',
      question: question,
      empathyOpening: '',
      conversationalBody: adaptiveBody,
      lawSummary: lawPrimary?.plainSummary ?? '',
      customarySummary: customaryPrimary?.plainSummary ?? '',
      storySummary: storyPrimary?.plainSummary ?? '',
      practicalNextSteps: _buildContextualNextSteps(
        question,
        lawPrimary,
        customaryPrimary,
      ),
      citedChunks: retrieval.allChunks,
      matchedLexicon: retrieval.matchedLexicon,
      suggestedReferrals: retrieval.suggestedReferrals,
      engineSource: AnswerEngineSource.offlineGroundedRag,
      createdAt: DateTime.now(),
    );
  }

  /// Cleverly selects and blends Ugandan law, customary reality, a woman's
  /// story, deeper body details, practical steps, or verified call codes
  /// depending on what the user specifically asked.
  String _composeAdaptiveFallback({
    required String question,
    required KnowledgeChunk? law,
    required KnowledgeChunk? customary,
    required KnowledgeChunk? story,
    List<ReferralService> referrals = const [],
    List<String> nextSteps = const [],
  }) {
    final q = question.toLowerCase();
    final asksCallCodesOrNumbers = _asksForCallCodesOrContacts(q);
    final asksMoreInfoOrWhy = RegExp(
      r'\b(more\s+info|more\s+information|tell\s+me\s+more|more\s+details?|'
      r'details?|explain|elaborate|why|go\s+on|continue|meaning|what\s+does\s+that\s+mean)\b',
    ).hasMatch(q);
    final asksHow = RegExp(
      r'\b(how|steps|step\s+by\s+step|what\s+next|what\s+should\s+i\s+do\s+next)\b',
    ).hasMatch(q);
    final asksLawOnly = RegExp(
      r'\b(law|legal|court|constitution|act|right|rights|illegal|crime|order|pf3)\b',
    ).hasMatch(q);
    final asksStory = RegExp(
      r'\b(story|stories|anyone else|other women|experience|happened to)\b',
    ).hasMatch(q);
    final asksFamilyCustom = RegExp(
      r'\b(family|clan|elders|father|uncle|parents|in-laws|tradition|custom|lc1)\b',
    ).hasMatch(q);

    if (asksCallCodesOrNumbers && referrals.isNotEmpty) {
      final lines = <String>[
        'Here are the verified free support numbers and call codes you can use right now:',
      ];
      for (final r in referrals.take(3)) {
        final smsPart =
            r.smsNumber.trim().isNotEmpty ? ' (or ${r.smsNumber})' : '';
        lines.add('${r.name}: call ${r.phone}$smsPart — ${r.notes}');
      }
      return lines.join('\n\n');
    }

    if (asksHow && !asksLawOnly && !asksStory) {
      final parts = <String>[];
      if (customary != null && customary.body.trim().isNotEmpty) {
        parts.add(customary.body.trim());
      }
      if (nextSteps.isNotEmpty) {
        parts.add(nextSteps.map((s) => '• $s').join('\n'));
      }
      if (parts.isNotEmpty) return parts.join('\n\n');
    }

    if (asksMoreInfoOrWhy && !asksStory) {
      final parts = <String>[];
      if (law != null && law.body.trim().isNotEmpty) {
        parts.add(law.body.trim());
      }
      if (customary != null && customary.body.trim().isNotEmpty) {
        parts.add(customary.body.trim());
      }
      if (parts.isNotEmpty) return parts.join('\n\n');
    }

    final parts = <String>[_buildEmpathyOpening(question)];

    if (asksStory && story != null) {
      parts.add(story.plainSummary);
      if (customary != null) parts.add(customary.plainSummary);
    } else if (asksLawOnly && !asksFamilyCustom && law != null) {
      parts.add(law.plainSummary);
    } else if (asksFamilyCustom && !asksLawOnly && customary != null) {
      parts.add(customary.plainSummary);
      if (law != null) parts.add(law.plainSummary);
    } else {
      if (law != null) parts.add(law.plainSummary);
      if (customary != null) parts.add(customary.plainSummary);
    }

    return parts.where((p) => p.trim().isNotEmpty).join('\n\n');
  }

  Future<GroundedAnswer> execute(
    String rawQuestion, {
    List<ConversationMemoryTurn> history = const [],
  }) {
    return executeStreaming(rawQuestion, history: history, onToken: (_) {});
  }

  bool _asksForCallCodesOrContacts(String lowerQuestion) {
    return RegExp(
      r'\b(call\s+codes?|short\s+codes?|dial\s+codes?|which\s+code|what\s+code|'
      r'which\s+number|what\s+number|phone\s+number|numbers|helpline|hotline|'
      r'who\s+(do|should|can)\s+i\s+call|dial|contact|contacts)\b',
    ).hasMatch(lowerQuestion);
  }

  bool _looksLikeTopicFollowUp(
    String question, {
    required bool hasActiveInDomainHistory,
  }) {
    final q = question.toLowerCase().trim();
    if (q.isEmpty) return false;
    final hasExplicitFollowUpCue = RegExp(
      r'\b(why|how|he|him|his|she|her|they|them|their|it|that|this|these|those|one|ones|'
      r'still|also|else|more|info|information|details?|explain|elaborate|meaning|'
      r'earlier|before|first|previously|above|remember|i\s+told\s+you|i\s+said|we\s+talked|my\s+name|'
      r'continue|go\s+on|next|after\s+that|and\s+then|steps|step\s+by\s+step|examples?|'
      r'refuse|refuses|what\s+if|what\s+next|what\s+else|what\s+about|where|when|'
      r'who\s+can|who\s+do|who\s+should|can\s+they|can\s+he|can\s+i|should\s+i|do\s+i|'
      r'which|give\s+me|send\s+me|share|tell\s+me|show\s+me|'
      r'call\s+codes?|short\s+codes?|codes?|number|numbers|dial|contact|contacts|'
      r'free|cost|hours|open|located|location|address|yes|please)\b',
    ).hasMatch(q);
    if (hasExplicitFollowUpCue) return true;

    // Inside an already active in-domain chat, short non-out-of-scope
    // questions naturally continue the active conversation.
    final wordCount = q.split(RegExp(r'\s+')).length;
    return hasActiveInDomainHistory && wordCount <= 12;
  }

  /// Detects a generic/minimal follow-up prompt (e.g. "why", "how",
  /// "give me more info") that relies on an earlier anchor turn for its topic.
  bool _isGenericFollowUpPrompt(String text) {
    final clean = text.trim().toLowerCase();
    if (clean.isEmpty) return true;
    final words = clean.split(RegExp(r'\s+'));
    if (words.length <= 5 && !UkweliScopeGuard.isInDomain(clean)) {
      return true;
    }
    return RegExp(
      r'^(why|how|more|more\s+info|give\s+me\s+more\s+info(rmation)?|'
      r'tell\s+me\s+more|explain(\s+more)?|elaborate|continue|go\s+on|'
      r'what\s+next|what\s+else|and\s+then|so|really)[\s?!.,]*$',
      caseSensitive: false,
    ).hasMatch(clean);
  }

  /// Builds a topic-preserving retrieval query across multi-turn follow-ups.
  /// Walks backwards through [safeHistory] to keep the latest substantive
  /// anchor topic alive even across chained follow-ups like:
  /// "What is TFGV?" -> "give me more info" -> "how" -> "why".
  String _buildContextualQuery(
    List<ConversationMemoryTurn> safeHistory,
    String currentQuestion,
  ) {
    if (safeHistory.isEmpty) return currentQuestion;

    ConversationMemoryTurn? anchorTurn;
    for (var i = safeHistory.length - 1; i >= 0; i--) {
      final candidate = safeHistory[i];
      if (!_isGenericFollowUpPrompt(candidate.question)) {
        anchorTurn = candidate;
        break;
      }
    }

    final latestTurn = safeHistory.last;
    final parts = <String>[];
    if (anchorTurn != null) {
      parts.add(anchorTurn.question);
    }
    if (latestTurn != anchorTurn) {
      parts.add(latestTurn.question);
    }
    if (latestTurn.replySummary.trim().isNotEmpty) {
      parts.add(latestTurn.replySummary.trim());
    }
    parts.add(currentQuestion);
    return parts.join(' ');
  }

  List<ConversationMemoryTurn> _filterInScopeHistory(
    List<ConversationMemoryTurn> history,
  ) {
    return history
        .where(
          (turn) =>
              !UkweliScopeGuard.isExplicitlyOutOfScope(turn.question) &&
              !UkweliScopeGuard.isRefusalSummary(turn.replySummary),
        )
        .toList(growable: false);
  }

  bool _hasInDomainHistory(List<ConversationMemoryTurn> safeHistory) {
    return safeHistory.any(
      (turn) =>
          UkweliScopeGuard.isInDomain(turn.question) ||
          UkweliScopeGuard.isInDomain(turn.replySummary),
    );
  }

  bool _historyHasCrisis(List<ConversationMemoryTurn> safeHistory) {
    return safeHistory.any(
      (turn) => UkweliScopeGuard.isEmergencyOrCrisis(turn.question),
    );
  }

  GroundedAnswer _buildOutOfScopeRefusal(
    String question, {
    required void Function(String accumulatedText) onToken,
  }) {
    const refusal = UkweliScopeGuard.outOfScopeRefusalMessage;
    onToken(refusal);
    return GroundedAnswer(
      id: 'ans_${DateTime.now().microsecondsSinceEpoch}',
      question: question,
      empathyOpening: '',
      lawSummary: '',
      customarySummary: '',
      storySummary: '',
      practicalNextSteps: const [],
      citedChunks: const [],
      matchedLexicon: const [],
      suggestedReferrals: const [],
      engineSource: AnswerEngineSource.offlineGroundedRag,
      createdAt: DateTime.now(),
      isConversational: true,
      conversationalBody: refusal,
    );
  }

  Future<GroundedAnswer> _answerInDomainWithoutKbMatch(
    String question, {
    List<ConversationMemoryTurn> history = const [],
    required void Function(String accumulatedText) onToken,
  }) async {
    final wantsContacts = _asksForCallCodesOrContacts(question.toLowerCase());
    final allReferrals = wantsContacts
        ? await _knowledgeRepository.getReferrals()
        : const <ReferralService>[];
    final prioritizedReferrals = allReferrals.where(
      (r) =>
          r.id == 'ref-upf-cfpu' ||
          r.id == 'ref-sauti-116' ||
          r.id == 'ref-fida-uganda' ||
          r.id == 'ref-mifumi-uganda',
    ).take(3).toList(growable: false);

    final buffer = StringBuffer();
    await for (final token in _gemmaService.streamDomainScopedReply(
      question,
      history: history,
      referrals: prioritizedReferrals,
    )) {
      buffer.write(token);
      onToken(buffer.toString().trimLeft());
    }

    final streamed = buffer.toString().trim();
    if (streamed.isNotEmpty) {
      return GroundedAnswer(
        id: 'ans_${DateTime.now().microsecondsSinceEpoch}',
        question: question,
        empathyOpening: '',
        lawSummary: '',
        customarySummary: '',
        storySummary: '',
        practicalNextSteps: const [],
        citedChunks: const [],
        matchedLexicon: const [],
        suggestedReferrals: prioritizedReferrals,
        engineSource: AnswerEngineSource.gemmaOnDevice,
        createdAt: DateTime.now(),
        isConversational: prioritizedReferrals.isEmpty,
        conversationalBody: streamed,
      );
    }

    final fallback = wantsContacts && prioritizedReferrals.isNotEmpty
        ? _composeAdaptiveFallback(
            question: question,
            law: null,
            customary: null,
            story: null,
            referrals: prioritizedReferrals,
          )
        : 'I am here to support you with information about Technology-Facilitated '
            'Gender-Based Violence (TFGBV / TFGV), digital rights, and online safety. '
            'I do not have a specific offline guide matching that exact phrase yet, '
            'but you can ask about online harassment, non-consensual photo sharing, '
            'WhatsApp blackmail, doxxing, digital privacy, or check the Support tab '
            'for free confidential Ugandan helplines like Sauti 116 and FIDA-Uganda.';
    onToken(fallback);
    return GroundedAnswer(
      id: 'ans_${DateTime.now().microsecondsSinceEpoch}',
      question: question,
      empathyOpening: '',
      lawSummary: '',
      customarySummary: '',
      storySummary: '',
      practicalNextSteps: const [],
      citedChunks: const [],
      matchedLexicon: const [],
      suggestedReferrals: prioritizedReferrals,
      engineSource: AnswerEngineSource.offlineGroundedRag,
      createdAt: DateTime.now(),
      isConversational: prioritizedReferrals.isEmpty,
      conversationalBody: fallback,
    );
  }

  Future<GroundedAnswer> _answerConversationally(
    String question, {
    List<ConversationMemoryTurn> history = const [],
    required void Function(String accumulatedText) onToken,
  }) async {
    final buffer = StringBuffer();
    await for (final token in _gemmaService.streamConversationalReply(
      question,
      history: history,
    )) {
      buffer.write(token);
      onToken(buffer.toString().trimLeft());
    }

    final streamed = buffer.toString().trim();
    if (streamed.isNotEmpty) {
      return GroundedAnswer(
        id: 'ans_${DateTime.now().microsecondsSinceEpoch}',
        question: question,
        empathyOpening: '',
        lawSummary: '',
        customarySummary: '',
        storySummary: '',
        practicalNextSteps: const [],
        citedChunks: const [],
        matchedLexicon: const [],
        suggestedReferrals: const [],
        engineSource: AnswerEngineSource.gemmaOnDevice,
        createdAt: DateTime.now(),
        isConversational: true,
        conversationalBody: streamed,
      );
    }

    final fallback = _buildConversationalFallback(question);
    onToken(fallback);
    return GroundedAnswer(
      id: 'ans_${DateTime.now().microsecondsSinceEpoch}',
      question: question,
      empathyOpening: '',
      lawSummary: '',
      customarySummary: '',
      storySummary: '',
      practicalNextSteps: const [],
      citedChunks: const [],
      matchedLexicon: const [],
      suggestedReferrals: const [],
      engineSource: AnswerEngineSource.offlineGroundedRag,
      createdAt: DateTime.now(),
      isConversational: true,
      conversationalBody: fallback,
    );
  }

  String _buildConversationalFallback(String question) {
    final q = question.toLowerCase();
    if (q.contains('good morning') ||
        q.contains('wasuze otya') ||
        q.contains('oraire ota')) {
      return 'Good morning! I am Ukweli, your private offline companion—everything we talk about stays on your phone. Whenever you are ready, you can ask me about Technology-Facilitated Gender-Based Violence (TFGBV), digital rights, online safety, or women\'s rights and local support.';
    }
    if (q.contains('good afternoon') || q.contains('osiibye otya')) {
      return 'Good afternoon! You are safe here, and nothing leaves your phone. How can I support you today with TFGBV, digital rights, online safety, or local support?';
    }
    if (q.contains('good evening') || q.contains('good night')) {
      return 'Good evening. Take your time—everything you share stays privately on your phone. How can I support you with digital rights, online safety, or TFGBV information tonight?';
    }
    if (q.contains('who are you') ||
        q.contains('your name') ||
        q.contains('what is ukweli') ||
        q.contains('what can you do') ||
        q.contains('what do you do') ||
        q.contains('how can you help')) {
      return 'I am Ukweli, a private offline companion created by Pollicy. I am built specifically to support you with plain-language information on Technology-Facilitated Gender-Based Violence (TFGBV / TFGV), digital rights, online safety, and related women\'s rights and free local support services in Uganda.';
    }
    if (q.contains('thank') || q.contains('webale') || q.contains('apwoyo')) {
      return 'You are always welcome. Remember you do not walk alone—and you can tap Quick Exit at the top right anytime to clear our conversation.';
    }
    if (q.contains('hello') ||
        q.contains('hi') ||
        q.contains('hey') ||
        q.contains('oli otya') ||
        q.contains('kop ango') ||
        q.contains('agandi') ||
        q.contains('how are you')) {
      return 'Hello! I am here to support you privately without internet. You can ask me about TFGBV, digital rights, online harassment, digital privacy, or finding trusted local support.';
    }
    return UkweliScopeGuard.outOfScopeRefusalMessage;
  }

  String _stripHeadingsForLivePreview(String raw) {
    return raw
        .replaceAll(RegExp(r'\b(EMPATHY|LAW|CUSTOMARY|STORY|STEPS)\s*:\s*'), '')
        .trimLeft();
  }

  String _buildEmpathyOpening(String question) {
    final q = question.toLowerCase();
    if (UkweliScopeGuard.isEmergencyOrCrisis(question)) {
      return 'Your life and immediate safety come first right now—if you are still in danger, please move to a safe place with a trusted person or call Uganda Police Emergency (999 / 112) or Sauti 116 (free, 24/7) immediately.';
    }
    if (q.contains('rape') || q.contains('assault') || q.contains('forced')) {
      return 'What happened is not your fault, and your health and safety come first right now.';
    }
    if (q.contains('bride') || q.contains('dowry') || q.contains('cows')) {
      return 'You do not have to stay in harm because bride price was paid—you are not alone.';
    }
    if (q.contains('land') || q.contains('widow') || q.contains('evict')) {
      return 'Your home and livelihood matter, and you have real legal protections against being pushed off family land.';
    }
    if (q.contains('child') || q.contains('school') || q.contains('custody')) {
      return 'You have every right to seek support for your children, whether you were formally married or not.';
    }
    if (q.contains('whatsapp') ||
        q.contains('photo') ||
        q.contains('blackmail') ||
        q.contains('tfgbv') ||
        q.contains('tfgv') ||
        q.contains('digital') ||
        q.contains('online') ||
        q.contains('doxx') ||
        q.contains('cyber')) {
      return 'Online threats, harassment, and blackmail are never your fault—your digital rights and safety matter, and you do not have to face this alone.';
    }
    return 'Thank you for trusting Ukweli. You deserve safety, clarity, and people standing beside you.';
  }

  List<String> _buildContextualNextSteps(
    String question,
    KnowledgeChunk? law,
    KnowledgeChunk? customary,
  ) {
    final q = question.toLowerCase();
    if (q.contains('kill') ||
        q.contains('murder') ||
        q.contains('stab') ||
        q.contains('chok') ||
        q.contains('strangl') ||
        q.contains('weapon') ||
        q.contains('panga') ||
        q.contains('knife') ||
        q.contains('gun') ||
        q.contains('in danger')) {
      return const [
        'Get to a safe place immediately (a trusted neighbour, relative, clinic, or police station) and call 999 / 112 if he is still near you.',
        'Call Sauti 116 (free, 24/7) or MIFUMI (0800 200 250) right now for urgent shelter and crisis support.',
        'Go straight to the Police Child and Family Protection Unit (CFPU) for a serious criminal report, write down your SD Reference Number, and request free Police Form 3 (PF3) if you are injured.',
      ];
    }
    if (q.contains('rape') || q.contains('assault') || q.contains('pep')) {
      return const [
        'Visit a Health Centre III, IV, or hospital within 72 hours for free PEP medicine and care—no police report is required first.',
        'Call Sauti 116 (free, 24/7) to speak privately with a counsellor before deciding your next step.',
        'If you choose to report later, keep any evidence safely and ask Police CFPU for PF3A documentation.',
      ];
    }
    if (q.contains('bride') || q.contains('dowry') || q.contains('husband')) {
      return const [
        'Speak privately with a MIFUMI or FIDA-Uganda paralegal who can calmly explain the 2015 Supreme Court ruling to your family.',
        'Ask a trusted sister or women\'s group leader to accompany you to the LC1 Women\'s Secretary or Magistrate\'s Court.',
        'If you feel unsafe tonight, call MIFUMI (0800 200 250) or Sauti 116 for free emergency shelter and advice.',
      ];
    }
    if (q.contains('land') || q.contains('widow') || q.contains('kibanja')) {
      return const [
        'Do not sign any clan or sale paper under pressure; keep photos of LC1 letters, busuulu receipts, and bills with a trusted friend.',
        'Contact FIDA-Uganda (+256 800 111 511) or your District Probation Officer to warn buyers and lodge a caveat.',
        'Involve your LC1 Secretary for Women\'s Affairs if relatives threaten unlawful eviction.',
      ];
    }
    if (q.contains('child') || q.contains('school') || q.contains('custody')) {
      return const [
        'Gather simple proof of expenses: school fee slips, clinic cards, and the father\'s contact details.',
        'Visit your Sub-County or District Probation and Social Welfare Officer for a free written maintenance agreement.',
        'Call FIDA-Uganda (+256 800 111 511) if you need help applying for a Family and Children Court order.',
      ];
    }
    if (q.contains('whatsapp') ||
        q.contains('photo') ||
        q.contains('blackmail') ||
        q.contains('tfgbv') ||
        q.contains('tfgv') ||
        q.contains('digital') ||
        q.contains('online') ||
        q.contains('doxx') ||
        q.contains('cyber')) {
      return const [
        'Save clear screenshots showing the sender\'s phone number or profile URL, dates, and exact threats before blocking.',
        'Turn on Two-Step Verification and check WhatsApp Linked Devices / account login activity to remove unknown devices.',
        'Do not send blackmail money—call FIDA-Uganda (+256 800 111 511) or report to the Police Cybercrime desk with your evidence.',
      ];
    }
    return _defaultNextSteps(question, true);
  }

  List<String> _defaultNextSteps(String question, bool hasReferrals) {
    return [
      'Write down dates, witnesses, and any clinic or police reference numbers (SD Ref) in a safe place.',
      'Bring a trusted friend, women\'s group sister, or paralegal whenever visiting LC1 or the Police Gender Desk (CFPU).',
      if (hasReferrals)
        'Call Sauti 116 (24/7) or FIDA-Uganda (+256 800 111 511) for free, confidential human support.',
    ];
  }
}
