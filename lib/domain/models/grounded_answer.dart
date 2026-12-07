import 'knowledge_chunk.dart';
import 'lexicon_entry.dart';
import 'referral_service.dart';

enum AnswerEngineSource {
  gemmaOnDevice('Private on your phone'),
  offlineGroundedRag('Offline community guide');

  const AnswerEngineSource(this.badgeLabel);
  final String badgeLabel;

  static AnswerEngineSource fromName(String? raw) {
    return raw == 'gemmaOnDevice'
        ? AnswerEngineSource.gemmaOnDevice
        : AnswerEngineSource.offlineGroundedRag;
  }
}

/// A single Ukweli response — either a warm conversational reply (greetings,
/// identity, general check-ins) or a structured 3-pillar grounded answer from
/// the local Uganda community knowledge base.
class GroundedAnswer {
  const GroundedAnswer({
    required this.id,
    required this.question,
    required this.empathyOpening,
    required this.lawSummary,
    required this.customarySummary,
    required this.storySummary,
    required this.practicalNextSteps,
    required this.citedChunks,
    required this.matchedLexicon,
    required this.suggestedReferrals,
    required this.engineSource,
    required this.createdAt,
    this.isConversational = false,
    this.conversationalBody = '',
  });

  final String id;
  final String question;
  final String empathyOpening;
  final String lawSummary;
  final String customarySummary;
  final String storySummary;
  final List<String> practicalNextSteps;
  final List<KnowledgeChunk> citedChunks;
  final List<LexiconEntry> matchedLexicon;
  final List<ReferralService> suggestedReferrals;
  final AnswerEngineSource engineSource;
  final DateTime createdAt;

  /// True for everyday greetings, identity questions, or general conversation
  /// that do not require a 3-pillar legal/customary breakdown.
  final bool isConversational;

  /// Full conversational reply text when [isConversational] is true (or when
  /// the on-device model writes natural prose).
  final String conversationalBody;

  /// Compact memory summary of Ukweli's reply for continual multi-turn context.
  String toMemorySummary() {
    if (isConversational && conversationalBody.trim().isNotEmpty) {
      return _truncate(conversationalBody.trim(), 240);
    }
    final parts = <String>[
      if (conversationalBody.trim().isNotEmpty) conversationalBody.trim(),
      if (lawSummary.trim().isNotEmpty) 'Law: ${lawSummary.trim()}',
      if (customarySummary.trim().isNotEmpty)
        'Community: ${customarySummary.trim()}',
    ];
    return _truncate(parts.join(' '), 280);
  }

  static String _truncate(String s, int max) =>
      s.length <= max ? s : '${s.substring(0, max - 1)}…';

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'question': question,
      'empathy_opening': empathyOpening,
      'law_summary': lawSummary,
      'customary_summary': customarySummary,
      'story_summary': storySummary,
      'practical_next_steps': practicalNextSteps,
      'cited_chunks': citedChunks
          .map(
            (c) => {
              'id': c.id,
              'pillar': c.pillar.storageKey,
              'language': c.language,
              'title': c.title,
              'plain_summary': c.plainSummary,
              'body': c.body,
              'topic_tags': c.topicTags,
              'region': c.region,
              'source_attribution': c.sourceAttribution,
              'consent_status': c.consentStatus,
              'updated_at': c.updatedAt,
            },
          )
          .toList(growable: false),
      'matched_lexicon': matchedLexicon
          .map(
            (l) => {
              'id': l.id,
              'term': l.term,
              'local_terms': l.localTerms,
              'english_concept': l.englishConcept,
              'lived_meaning': l.livedMeaning,
              'synonyms': l.synonyms,
              'updated_at': l.updatedAt,
            },
          )
          .toList(growable: false),
      'suggested_referrals': suggestedReferrals
          .map(
            (r) => {
              'id': r.id,
              'name': r.name,
              'category': r.category.storageKey,
              'district': r.district,
              'region': r.region,
              'phone': r.phone,
              'sms_number': r.smsNumber,
              'address': r.address,
              'hours': r.hours,
              'languages': r.languages,
              'is_free': r.isFree,
              'notes': r.notes,
              'verified_at': r.verifiedAt,
            },
          )
          .toList(growable: false),
      'engine_source': engineSource.name,
      'created_at': createdAt.toIso8601String(),
      'is_conversational': isConversational,
      'conversational_body': conversationalBody,
    };
  }

  factory GroundedAnswer.fromJson(Map<String, dynamic> json) {
    final stepsRaw = json['practical_next_steps'] as List<dynamic>? ?? const [];
    final chunksRaw = json['cited_chunks'] as List<dynamic>? ?? const [];
    final lexRaw = json['matched_lexicon'] as List<dynamic>? ?? const [];
    final refRaw = json['suggested_referrals'] as List<dynamic>? ?? const [];

    return GroundedAnswer(
      id: json['id'] as String? ?? '',
      question: json['question'] as String? ?? '',
      empathyOpening: json['empathy_opening'] as String? ?? '',
      lawSummary: json['law_summary'] as String? ?? '',
      customarySummary: json['customary_summary'] as String? ?? '',
      storySummary: json['story_summary'] as String? ?? '',
      practicalNextSteps: stepsRaw.map((e) => e.toString()).toList(growable: false),
      citedChunks: chunksRaw
          .whereType<Map<String, dynamic>>()
          .map(KnowledgeChunk.fromJson)
          .toList(growable: false),
      matchedLexicon: lexRaw
          .whereType<Map<String, dynamic>>()
          .map(LexiconEntry.fromJson)
          .toList(growable: false),
      suggestedReferrals: refRaw
          .whereType<Map<String, dynamic>>()
          .map(ReferralService.fromJson)
          .toList(growable: false),
      engineSource: AnswerEngineSource.fromName(
        json['engine_source'] as String?,
      ),
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
      isConversational: json['is_conversational'] == true,
      conversationalBody: json['conversational_body'] as String? ?? '',
    );
  }

  /// Builds a calm, natural spoken script for offline voice playback
  /// (with any Markdown syntax stripped so TTS reads smoothly).
  String toSpokenScript() {
    String clean(String raw) => raw
        .replaceAllMapped(
          RegExp(r'\[([^\]]+)\]\(([^)]+)\)'),
          (m) => m.group(1) ?? '',
        )
        .replaceAll(RegExp(r'^\s{0,3}#{1,6}\s+', multiLine: true), '')
        .replaceAll(RegExp(r'^\s{0,3}>\s?', multiLine: true), '')
        .replaceAll(RegExp(r'^\s*[-*•]\s+', multiLine: true), '')
        .replaceAllMapped(RegExp(r'\*\*([^*]+)\*\*'), (m) => m.group(1) ?? '')
        .replaceAllMapped(RegExp(r'__([^_]+)__'), (m) => m.group(1) ?? '')
        .replaceAllMapped(
          RegExp(r'(?<!\*)\*([^*]+)\*(?!\*)'),
          (m) => m.group(1) ?? '',
        )
        .replaceAllMapped(RegExp(r'`([^`]+)`'), (m) => m.group(1) ?? '')
        .trim();

    if (conversationalBody.trim().isNotEmpty) {
      return clean(conversationalBody);
    }
    final buffer = StringBuffer();
    if (empathyOpening.trim().isNotEmpty) {
      buffer.writeln(clean(empathyOpening));
    }
    if (lawSummary.trim().isNotEmpty) {
      buffer.writeln('What Ugandan law says. ${clean(lawSummary)}');
    }
    if (customarySummary.trim().isNotEmpty) {
      buffer.writeln(
        'How this works in our communities. ${clean(customarySummary)}',
      );
    }
    if (storySummary.trim().isNotEmpty) {
      buffer.writeln(
        'From a woman who walked this path. ${clean(storySummary)}',
      );
    }
    if (practicalNextSteps.isNotEmpty) {
      buffer.writeln('Practical steps you can consider.');
      for (final step in practicalNextSteps.take(3)) {
        buffer.writeln(clean(step));
      }
    }
    return buffer.toString().trim();
  }
}
