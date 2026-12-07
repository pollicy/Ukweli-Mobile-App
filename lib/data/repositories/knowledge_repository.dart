import '../../domain/models/kb_sync_models.dart';
import '../../domain/models/knowledge_chunk.dart';
import '../../domain/models/lexicon_entry.dart';
import '../../domain/models/referral_service.dart';
import '../services/github_kb_sync_service.dart';
import '../services/local_kb_database.dart';
import 'preferences_repository.dart';

/// Result of Ukweli's pillar-balanced offline RAG retrieval.
class RagRetrievalResult {
  const RagRetrievalResult({
    required this.lawChunks,
    required this.customaryChunks,
    required this.storyChunks,
    required this.matchedLexicon,
    required this.suggestedReferrals,
    required this.topScore,
  });

  final List<KnowledgeChunk> lawChunks;
  final List<KnowledgeChunk> customaryChunks;
  final List<KnowledgeChunk> storyChunks;
  final List<LexiconEntry> matchedLexicon;
  final List<ReferralService> suggestedReferrals;

  /// Highest relevance score across local knowledge chunks (`0` = no match).
  final double topScore;

  /// True when the question genuinely matches Ukweli's knowledge base.
  bool get hasStrongMatch => topScore >= 5.0;

  List<KnowledgeChunk> get allChunks => [
        ...lawChunks,
        ...customaryChunks,
        ...storyChunks,
      ];

  /// Interleaves top hits across all 3 pillars (`law[0]`, `customary[0]`,
  /// `story[0]`, then secondary hits) so the LLM context window receives
  /// balanced 3-pillar grounding instead of dropping stories.
  List<KnowledgeChunk> get pillarBalancedChunks {
    final balanced = <KnowledgeChunk>[];
    final maxLen = [
      lawChunks.length,
      customaryChunks.length,
      storyChunks.length,
    ].reduce((a, b) => a > b ? a : b);
    for (var i = 0; i < maxLen; i++) {
      if (i < lawChunks.length) balanced.add(lawChunks[i]);
      if (i < customaryChunks.length) balanced.add(customaryChunks[i]);
      if (i < storyChunks.length) balanced.add(storyChunks[i]);
    }
    return balanced;
  }
}

/// Single source of truth for Ukweli's local SQLite knowledge base,
/// lexicon-expanded 3-pillar RAG retrieval, and public GitHub sync.
class KnowledgeRepository {
  KnowledgeRepository({
    required this._database,
    required this._syncService,
    required this._preferences,
  });

  final LocalKbDatabase _database;
  final GitHubKbSyncService _syncService;
  final PreferencesRepository _preferences;

  static const Set<String> _stopWords = {
    'the', 'and', 'for', 'that', 'this', 'with', 'from', 'what', 'when',
    'where', 'which', 'have', 'has', 'had', 'are', 'was', 'were', 'will',
    'would', 'should', 'could', 'can', 'about', 'into', 'your', 'they',
    'them', 'their', 'she', 'her', 'his', 'him', 'you', 'our', 'not',
    'but', 'says', 'said', 'must', 'does', 'did', 'how', 'why', 'who',
    'been', 'being', 'also', 'very', 'just', 'then', 'than', 'only',
    'all', 'any', 'get', 'got', 'let', 'may', 'now', 'out', 'own',
    'say', 'see', 'too', 'try', 'use', 'way', 'tell', 'write', 'make',
    'give', 'help', 'please', 'want', 'need', 'like', 'know', 'more',
    'some', 'good', 'much', 'many', 'act', 'code', 'play', 'role',
    'pretend', 'story', 'question', 'answer', 'thing', 'things',
  };

  static const Set<String> _shortDomainTerms = {'2fa', 'pf3', 'lc1', 'gbv', 'pep'};

  Future<KbStats> getStats() => _database.getStats();

  Future<List<KnowledgeChunk>> getAllChunks({KnowledgePillar? pillar}) =>
      _database.getAllChunks(pillar: pillar);

  Future<List<LexiconEntry>> getAllLexicon() => _database.getAllLexicon();

  Future<List<ReferralService>> getReferrals({
    ReferralCategory? category,
    String? searchQuery,
  }) =>
      _database.getAllReferrals(category: category, searchQuery: searchQuery);

  /// Performs Lexicon-Expanded, Pillar-Balanced Local RAG retrieval:
  /// 1. Matches local-language & plain terms against the community lexicon.
  /// 2. Expands the query terms with lexicon synonyms.
  /// 3. Runs SQLite FTS5 + weighted lexical scoring.
  /// 4. Returns balanced top hits across Ugandan Law, Customary Practice,
  ///    and Women's Stories plus matching Ugandan support services.
  Future<RagRetrievalResult> retrieveForQuestion(String question) async {
    final normalizedQ = question.toLowerCase();
    final rawTokens = _tokenize(normalizedQ);

    final allLexicon = await _database.getAllLexicon();
    final scoredLexicon = <({LexiconEntry entry, double score})>[];
    final expandedTerms = <String>{...rawTokens};

    for (final entry in allLexicon) {
      final termAndSynonyms = [
        entry.term,
        ...entry.synonyms,
        ...entry.localTerms.values,
      ].join(' ').toLowerCase();

      double lexScore = 0;
      for (final syn in entry.synonyms) {
        if (syn.length >= 3 && _containsPhrase(normalizedQ, syn.toLowerCase())) {
          lexScore += syn.contains(' ') ? 12.0 : 8.0;
        }
      }
      for (final local in entry.localTerms.values) {
        final words = local.toLowerCase().split(RegExp(r'[\s/]+'));
        if (words.any((w) => w.length >= 3 && _containsPhrase(normalizedQ, w))) {
          lexScore += 10.0;
        }
      }
      for (final t in rawTokens) {
        if (t.length >= 4 && _containsPhrase(termAndSynonyms, t)) {
          lexScore += 2.0;
        }
      }

      if (lexScore > 0) {
        scoredLexicon.add((entry: entry, score: lexScore));
        for (final syn in entry.synonyms) {
          expandedTerms.addAll(_tokenize(syn.toLowerCase()));
        }
      }
    }

    scoredLexicon.sort((a, b) => b.score.compareTo(a.score));
    final matchedLexicon =
        scoredLexicon.map((s) => s.entry).toList(growable: false);

    final candidates = await _database.searchChunksFts(
      expandedTerms.toList(growable: false),
      limit: 24,
    );

    final scored = candidates.map((chunk) {
      final score = _scoreChunk(chunk, normalizedQ, rawTokens, expandedTerms);
      return (chunk: chunk, score: score);
    }).toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    final topScore = scored.isEmpty ? 0.0 : scored.first.score;

    List<KnowledgeChunk> pickPillar(KnowledgePillar pillar, int maxCount) {
      if (topScore < 5.0) return const [];
      return scored
          .where((s) => s.chunk.pillar == pillar && s.score > 0)
          .take(maxCount)
          .map((s) => s.chunk)
          .toList(growable: false);
    }

    final lawChunks = pickPillar(KnowledgePillar.statutoryLaw, 2);
    final customaryChunks = pickPillar(KnowledgePillar.customaryPractice, 2);
    final storyChunks = pickPillar(KnowledgePillar.womensStory, 2);

    final allReferrals = await _database.getAllReferrals();
    final referrals = topScore >= 5.0
        ? _selectReferrals(allReferrals, normalizedQ, expandedTerms)
        : const <ReferralService>[];

    return RagRetrievalResult(
      lawChunks: lawChunks,
      customaryChunks: customaryChunks,
      storyChunks: storyChunks,
      matchedLexicon:
          topScore >= 5.0 ? matchedLexicon.take(4).toList(growable: false) : const [],
      suggestedReferrals: referrals,
      topScore: topScore,
    );
  }

  /// Checks the single configured public GitHub update feed for a newer edition.
  Future<KbUpdateCheckResult> checkForGitHubUpdate({
    String? urlOverride,
  }) async {
    final stats = await getStats();
    final savedUrl = await _preferences.getGithubManifestUrl();
    final url = (urlOverride ??
            (savedUrl.isNotEmpty
                ? savedUrl
                : GitHubKbSyncService.defaultCommunityManifestUrl))
        .trim();
    if (url.isEmpty) {
      return KbUpdateCheckResult(
        hasUpdate: false,
        localVersion: stats.packVersion,
      );
    }

    try {
      final manifest = await _syncService.fetchManifest(url);
      await _preferences.markKbCheckedNow();
      return KbUpdateCheckResult(
        hasUpdate: manifest.latestVersion > stats.packVersion,
        localVersion: stats.packVersion,
        remoteManifest: manifest,
      );
    } catch (e) {
      return KbUpdateCheckResult(
        hasUpdate: false,
        localVersion: stats.packVersion,
        errorMessage: 'Could not connect right now. Please try again on Wi-Fi.',
      );
    }
  }

  /// Downloads, verifies SHA-256, and atomically applies a newer GitHub KB pack.
  Future<KbStats> applyGitHubUpdate(
    KbManifest manifest, {
    String? urlOverride,
  }) async {
    final savedUrl = await _preferences.getGithubManifestUrl();
    final url = (urlOverride ??
            (savedUrl.isNotEmpty
                ? savedUrl
                : GitHubKbSyncService.defaultCommunityManifestUrl))
        .trim();
    final manifestUri = _syncService.normalizeManifestUri(url);
    final pack = await _syncService.downloadAndVerifyPack(
      manifest,
      manifestUri: manifestUri,
    );
    await _database.applyKnowledgePack(pack);
    await _preferences.markKbCheckedNow();
    return getStats();
  }

  List<String> _tokenize(String text) {
    return text
        .split(RegExp(r'[^a-z0-9]+'))
        .where(
          (w) =>
              (w.length >= 3 || _shortDomainTerms.contains(w)) &&
              !_stopWords.contains(w),
        )
        .toList(growable: false);
  }

  bool _containsPhrase(String text, String phrase) {
    final trimmed = phrase.trim();
    if (trimmed.isEmpty) return false;
    final escaped = RegExp.escape(trimmed);
    return RegExp('(^|[^a-z0-9])$escaped([^a-z0-9]|\$)').hasMatch(text);
  }

  double _scoreChunk(
    KnowledgeChunk chunk,
    String normalizedQuery,
    List<String> rawTokens,
    Set<String> expandedTerms,
  ) {
    double score = 0;
    final titleLower = chunk.title.toLowerCase();
    final summaryLower = chunk.plainSummary.toLowerCase();
    final bodyLower = chunk.body.toLowerCase();
    final tagsLower = chunk.topicTags.map((t) => t.toLowerCase()).toList();

    for (final tag in tagsLower) {
      if (tag.length >= 3 && _containsPhrase(normalizedQuery, tag)) {
        score += 10.0;
      }
    }

    for (final token in rawTokens) {
      if (_containsPhrase(titleLower, token)) score += 5.0;
      if (tagsLower.any((t) => _containsPhrase(t, token))) score += 4.5;
      if (_containsPhrase(summaryLower, token)) score += 2.5;
      if (_containsPhrase(bodyLower, token)) score += 1.2;
    }

    for (final term in expandedTerms) {
      if (rawTokens.contains(term)) continue;
      if (tagsLower.any((t) => _containsPhrase(t, term))) score += 2.0;
      if (_containsPhrase(titleLower, term)) score += 1.5;
      if (_containsPhrase(summaryLower, term)) score += 0.8;
    }

    return score;
  }

  List<ReferralService> _selectReferrals(
    List<ReferralService> all,
    String query,
    Set<String> terms,
  ) {
    final scored = all.map((r) {
      double score = 0;
      final hay =
          '${r.name} ${r.category.label} ${r.district} ${r.notes}'.toLowerCase();
      if (r.id == 'ref-sauti-116') score += 3.0;
      if (r.id == 'ref-fida-uganda') score += 2.5;

      if (query.contains('bride') ||
          query.contains('dowry') ||
          query.contains('shelter') ||
          query.contains('cows')) {
        if (r.id == 'ref-mifumi-uganda') score += 10.0;
      }
      if (query.contains('child') ||
          query.contains('school') ||
          query.contains('custody') ||
          query.contains('maintenance')) {
        if (r.id == 'ref-pswo-district') score += 9.0;
      }
      if (query.contains('police') ||
          query.contains('beating') ||
          query.contains('rape') ||
          query.contains('assault') ||
          query.contains('danger') ||
          query.contains('kill') ||
          query.contains('murder') ||
          query.contains('weapon') ||
          query.contains('attack') ||
          query.contains('stab') ||
          query.contains('chok') ||
          query.contains('emergency')) {
        if (r.id == 'ref-upf-cfpu') score += 18.0;
        if (r.id == 'ref-sauti-116') score += 14.0;
        if (r.id == 'ref-mifumi-uganda') score += 9.0;
      }
      if (query.contains('pdpo') ||
          query.contains('data protection') ||
          query.contains('data breach') ||
          query.contains('doxx') ||
          query.contains('erasure') ||
          query.contains('form 11') ||
          query.contains('personal data')) {
        if (r.id == 'ref-pdpo-uganda') score += 12.0;
      }
      if (query.contains('ucc') ||
          query.contains('telecom') ||
          query.contains('sim card') ||
          query.contains('spam')) {
        if (r.id == 'ref-ucc-complaints') score += 12.0;
      }
      if (query.contains('pollicy') ||
          query.contains('safetea') ||
          query.contains('alternate realities') ||
          query.contains('amplified abuse')) {
        if (r.id == 'ref-pollicy') score += 10.0;
      }
      if (query.contains('wougnet') ||
          query.contains('whrd') ||
          query.contains('holistic security') ||
          query.contains('disinformation')) {
        if (r.id == 'ref-wougnet') score += 10.0;
      }
      if (query.contains('cipesa') ||
          query.contains('sifa') ||
          query.contains('internet shutdown') ||
          query.contains('platform accountability')) {
        if (r.id == 'ref-cipesa') score += 10.0;
      }
      if (query.contains('unwanted witness') ||
          query.contains('privacy scorecard')) {
        if (r.id == 'ref-unwanted-witness') score += 10.0;
      }
      if (query.contains('tfgbv') ||
          query.contains('tfgv') ||
          query.contains('digital') ||
          query.contains('online') ||
          query.contains('whatsapp') ||
          query.contains('blackmail') ||
          query.contains('doxx') ||
          query.contains('cyber')) {
        if (r.id == 'ref-fida-uganda') score += 8.0;
        if (r.id == 'ref-upf-cfpu') score += 6.0;
        if (r.id == 'ref-pdpo-uganda') score += 5.0;
        if (r.id == 'ref-wougnet') score += 4.5;
        if (r.id == 'ref-pollicy') score += 4.0;
      }
      for (final t in terms) {
        if (_containsPhrase(hay, t)) score += 1.5;
      }
      return (service: r, score: score);
    }).toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    return scored.take(3).map((e) => e.service).toList(growable: false);
  }
}
