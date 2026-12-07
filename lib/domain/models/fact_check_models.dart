/// Supported languages for the Ukweli mobile fact-checking API (`en`, `fr`, `sw`).
enum FactCheckLanguage {
  english('en', 'English'),
  french('fr', 'Français'),
  kiswahili('sw', 'Kiswahili');

  const FactCheckLanguage(this.code, this.label);

  final String code;
  final String label;
}

/// Verdict categories returned by `/api/v1/mobile/verify`.
enum FactCheckVerdict {
  trueVerdict('true', 'Verified True'),
  falseVerdict('false', 'False'),
  partiallyTrue('partially-true', 'Partially True'),
  unverified('unverified', 'Unverified'),
  insufficientEvidence('insufficient-evidence', 'Insufficient Evidence'),
  notAClaim('not-a-claim', 'Not a Claim'),
  answer('answer', 'Information');

  const FactCheckVerdict(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static FactCheckVerdict fromApi(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'true' => FactCheckVerdict.trueVerdict,
      'false' => FactCheckVerdict.falseVerdict,
      'partially-true' => FactCheckVerdict.partiallyTrue,
      'unverified' => FactCheckVerdict.unverified,
      'insufficient-evidence' => FactCheckVerdict.insufficientEvidence,
      'not-a-claim' => FactCheckVerdict.notAClaim,
      'answer' => FactCheckVerdict.answer,
      _ => FactCheckVerdict.unverified,
    };
  }
}

enum FactCheckEvidenceStance {
  supports('supports', 'Supports'),
  contradicts('contradicts', 'Contradicts'),
  context('context', 'Context');

  const FactCheckEvidenceStance(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static FactCheckEvidenceStance fromApi(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'supports' => FactCheckEvidenceStance.supports,
      'contradicts' => FactCheckEvidenceStance.contradicts,
      _ => FactCheckEvidenceStance.context,
    };
  }
}

class FactCheckEvidenceItem {
  const FactCheckEvidenceItem({
    required this.point,
    required this.stance,
    required this.source,
  });

  final String point;
  final FactCheckEvidenceStance stance;
  final String source;

  factory FactCheckEvidenceItem.fromJson(Map<String, dynamic> json) {
    return FactCheckEvidenceItem(
      point: (json['point'] ?? '').toString().trim(),
      stance: FactCheckEvidenceStance.fromApi(json['stance']?.toString()),
      source: (json['source'] ?? '').toString().trim(),
    );
  }
}

class FactCheckSource {
  const FactCheckSource({
    required this.title,
    required this.url,
    required this.description,
    required this.source,
    required this.credibilityScore,
    required this.credibilityTier,
    required this.favicon,
    required this.rawJson,
    this.age,
    this.publishedDate,
  });

  final String title;
  final String url;
  final String description;
  final String source;
  final num? credibilityScore;
  final String credibilityTier;
  final String favicon;
  final String? age;
  final String? publishedDate;

  /// Original source JSON preserved for Section 8 follow-up `priorSources`.
  final Map<String, dynamic> rawJson;

  factory FactCheckSource.fromJson(Map<String, dynamic> json) {
    final scoreRaw = json['credibilityScore'];
    return FactCheckSource(
      title: (json['title'] ?? '').toString().trim(),
      url: (json['url'] ?? '').toString().trim(),
      description: (json['description'] ?? '').toString().trim(),
      source: (json['source'] ?? '').toString().trim(),
      credibilityScore: scoreRaw is num ? scoreRaw : null,
      credibilityTier: (json['credibilityTier'] ?? '').toString().trim(),
      favicon: (json['favicon'] ?? '').toString().trim(),
      age: json['age']?.toString(),
      publishedDate: json['publishedDate']?.toString(),
      rawJson: Map<String, dynamic>.from(json),
    );
  }
}

class FactCheckResult {
  const FactCheckResult({
    required this.claim,
    required this.answerType,
    required this.verdict,
    required this.confidence,
    required this.headline,
    required this.explanation,
    required this.evidence,
    required this.sources,
    required this.timestamp,
    required this.searchIterations,
    required this.totalSources,
    this.imageAnalysis,
    this.cached = false,
  });

  final String claim;
  final String answerType;
  final FactCheckVerdict verdict;
  final String confidence;
  final String headline;
  final String explanation;
  final List<FactCheckEvidenceItem> evidence;
  final List<FactCheckSource> sources;
  final String? imageAnalysis;
  final String timestamp;
  final int searchIterations;
  final int totalSources;
  final bool cached;

  factory FactCheckResult.fromJson(Map<String, dynamic> json) {
    final evidenceRaw = json['evidence'] as List<dynamic>? ?? const [];
    final sourcesRaw = json['sources'] as List<dynamic>? ?? const [];
    final imgRaw = json['imageAnalysis'];

    return FactCheckResult(
      claim: (json['claim'] ?? '').toString().trim(),
      answerType: (json['answerType'] ?? 'verification').toString().trim(),
      verdict: FactCheckVerdict.fromApi(json['verdict']?.toString()),
      confidence: (json['confidence'] ?? '').toString().trim().toLowerCase(),
      headline: (json['headline'] ?? '').toString().trim(),
      explanation: (json['explanation'] ?? '').toString().trim(),
      evidence: evidenceRaw
          .whereType<Map<String, dynamic>>()
          .map(FactCheckEvidenceItem.fromJson)
          .where((e) => e.point.isNotEmpty)
          .toList(growable: false),
      sources: sourcesRaw
          .whereType<Map<String, dynamic>>()
          .map(FactCheckSource.fromJson)
          .where((s) => s.url.isNotEmpty || s.title.isNotEmpty)
          .toList(growable: false),
      imageAnalysis: imgRaw is String
          ? imgRaw.trim()
          : imgRaw is Map<String, dynamic>
              ? (imgRaw['summary'] ?? imgRaw['description'] ?? '').toString().trim()
              : null,
      timestamp: (json['timestamp'] ?? '').toString(),
      searchIterations: (json['searchIterations'] as num?)?.toInt() ?? 0,
      totalSources: (json['totalSources'] as num?)?.toInt() ?? sourcesRaw.length,
      cached: json['cached'] == true,
    );
  }

  /// Builds a concise spoken script for Ukweli's offline voice playback.
  String toSpokenScript() {
    final buf = StringBuffer()
      ..writeln('${verdict.label}.')
      ..writeln(headline);
    if (explanation.isNotEmpty) {
      buf.writeln(explanation);
    }
    return buf.toString().trim();
  }
}

/// Follow-up context snapshot per Section 8 of `mobile doc.md`.
/// Truncates prior claim & answer to 2,000 chars and caps sources at 12.
class FactCheckFollowUpContext {
  const FactCheckFollowUpContext({
    required this.priorClaim,
    required this.priorAnswer,
    required this.priorSources,
  });

  final String priorClaim;
  final String priorAnswer;
  final List<FactCheckSource> priorSources;

  factory FactCheckFollowUpContext.fromResult(FactCheckResult result) {
    return FactCheckFollowUpContext(
      priorClaim: _truncate(result.claim, 2000),
      priorAnswer: _truncate('${result.headline} ${result.explanation}'.trim(), 2000),
      priorSources: result.sources.take(12).toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => {
        'priorClaim': _truncate(priorClaim, 2000),
        'priorAnswer': _truncate(priorAnswer, 2000),
        'priorSources': priorSources
            .take(12)
            .map((s) => s.rawJson)
            .toList(growable: false),
      };

  static String _truncate(String text, int maxLen) =>
      text.length <= maxLen ? text : text.substring(0, maxLen);
}

/// NDJSON stream events emitted by `POST /api/v1/mobile/verify`.
sealed class FactCheckStreamEvent {
  const FactCheckStreamEvent();

  bool get isTerminal => false;

  static FactCheckStreamEvent fromJson(Map<String, dynamic> json) {
    final type = (json['type'] ?? '').toString().trim().toLowerCase();
    return switch (type) {
      'status' => FactCheckStatusEvent(
          stage: (json['stage'] ?? '').toString().trim(),
          message: (json['message'] ?? '').toString().trim(),
        ),
      'queries' => FactCheckQueriesEvent(
          iteration: (json['iteration'] as num?)?.toInt() ?? 1,
          queries: (json['queries'] as List<dynamic>? ?? const [])
              .map((q) => q.toString())
              .where((q) => q.trim().isNotEmpty)
              .toList(growable: false),
        ),
      'found' => FactCheckFoundEvent(
          iteration: (json['iteration'] as num?)?.toInt() ?? 1,
          count: (json['count'] as num?)?.toInt() ?? 0,
          total: (json['total'] as num?)?.toInt() ?? 0,
        ),
      'image' => FactCheckImageEvent(
          analysis: json['analysis'] is String
              ? (json['analysis'] as String).trim()
              : json['analysis']?.toString() ?? '',
        ),
      'result' => FactCheckResultEvent(
          result: FactCheckResult.fromJson(
            (json['result'] as Map<String, dynamic>?) ?? const {},
          ),
        ),
      'refusal' => FactCheckRefusalEvent(
          message: (json['message'] ?? 'This request cannot be verified.')
              .toString()
              .trim(),
        ),
      'error' => FactCheckErrorEvent(
          message:
              (json['message'] ?? 'Verification failed.').toString().trim(),
        ),
      _ => throw FormatException('Unknown stream event type: "$type"'),
    };
  }
}

class FactCheckStatusEvent extends FactCheckStreamEvent {
  const FactCheckStatusEvent({required this.stage, required this.message});
  final String stage;
  final String message;
}

class FactCheckQueriesEvent extends FactCheckStreamEvent {
  const FactCheckQueriesEvent({required this.iteration, required this.queries});
  final int iteration;
  final List<String> queries;
}

class FactCheckFoundEvent extends FactCheckStreamEvent {
  const FactCheckFoundEvent({
    required this.iteration,
    required this.count,
    required this.total,
  });
  final int iteration;
  final int count;
  final int total;
}

class FactCheckImageEvent extends FactCheckStreamEvent {
  const FactCheckImageEvent({required this.analysis});
  final String analysis;
}

class FactCheckResultEvent extends FactCheckStreamEvent {
  const FactCheckResultEvent({required this.result});
  final FactCheckResult result;

  @override
  bool get isTerminal => true;
}

class FactCheckRefusalEvent extends FactCheckStreamEvent {
  const FactCheckRefusalEvent({required this.message});
  final String message;

  @override
  bool get isTerminal => true;
}

class FactCheckErrorEvent extends FactCheckStreamEvent {
  const FactCheckErrorEvent({required this.message});
  final String message;

  @override
  bool get isTerminal => true;
}

class FactCheckException implements Exception {
  const FactCheckException(
    this.message, {
    this.statusCode,
    this.retryAfterSeconds,
    this.resetAt,
  });

  final String message;
  final int? statusCode;
  final int? retryAfterSeconds;
  final DateTime? resetAt;

  @override
  String toString() => message;
}
