import 'knowledge_chunk.dart';
import 'lexicon_entry.dart';
import 'referral_service.dart';

/// Represents a versioned knowledge pack (initial seed or downloaded from GitHub).
class KnowledgePack {
  const KnowledgePack({
    required this.packVersion,
    required this.schemaVersion,
    required this.publishedAt,
    required this.publisher,
    required this.summary,
    required this.chunks,
    required this.lexicon,
    required this.referrals,
  });

  final int packVersion;
  final int schemaVersion;
  final String publishedAt;
  final String publisher;
  final String summary;
  final List<KnowledgeChunk> chunks;
  final List<LexiconEntry> lexicon;
  final List<ReferralService> referrals;

  factory KnowledgePack.fromJson(Map<String, dynamic> json) {
    final chunksJson = json['chunks'] as List<dynamic>? ?? const [];
    final lexiconJson = json['lexicon'] as List<dynamic>? ?? const [];
    final referralsJson = json['referrals'] as List<dynamic>? ?? const [];

    return KnowledgePack(
      packVersion: (json['pack_version'] as num?)?.toInt() ?? 1,
      schemaVersion: (json['schema_version'] as num?)?.toInt() ?? 1,
      publishedAt: json['published_at'] as String? ?? '',
      publisher: json['publisher'] as String? ?? 'Pollicy / Ukweli Community',
      summary: json['summary'] as String? ?? '',
      chunks: chunksJson
          .whereType<Map<String, dynamic>>()
          .map(KnowledgeChunk.fromJson)
          .toList(growable: false),
      lexicon: lexiconJson
          .whereType<Map<String, dynamic>>()
          .map(LexiconEntry.fromJson)
          .toList(growable: false),
      referrals: referralsJson
          .whereType<Map<String, dynamic>>()
          .map(ReferralService.fromJson)
          .toList(growable: false),
    );
  }
}

/// Remote manifest hosted in a public GitHub repository (e.g., raw.githubusercontent.com).
class KbManifest {
  const KbManifest({
    required this.latestVersion,
    required this.minSchemaVersion,
    required this.publishedAt,
    required this.packUrl,
    required this.sha256,
    required this.sizeBytes,
    required this.releaseNotes,
    this.contributorCount = 0,
  });

  final int latestVersion;
  final int minSchemaVersion;
  final String publishedAt;
  final String packUrl;
  final String sha256;
  final int sizeBytes;
  final String releaseNotes;
  final int contributorCount;

  factory KbManifest.fromJson(Map<String, dynamic> json) {
    return KbManifest(
      latestVersion: (json['latest_version'] as num?)?.toInt() ?? 1,
      minSchemaVersion: (json['min_schema_version'] as num?)?.toInt() ?? 1,
      publishedAt: json['published_at'] as String? ?? '',
      packUrl: json['pack_url'] as String? ?? '',
      sha256: (json['sha256'] as String? ?? '').toLowerCase(),
      sizeBytes: (json['size_bytes'] as num?)?.toInt() ?? 0,
      releaseNotes: json['release_notes'] as String? ?? '',
      contributorCount: (json['contributor_count'] as num?)?.toInt() ?? 0,
    );
  }

  String get humanSize {
    if (sizeBytes <= 0) return 'Small pack';
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

class KbStats {
  const KbStats({
    required this.packVersion,
    required this.publishedAt,
    required this.lawCount,
    required this.customaryCount,
    required this.storyCount,
    required this.lexiconCount,
    required this.referralCount,
  });

  final int packVersion;
  final String publishedAt;
  final int lawCount;
  final int customaryCount;
  final int storyCount;
  final int lexiconCount;
  final int referralCount;

  int get totalChunks => lawCount + customaryCount + storyCount;
}

class KbUpdateCheckResult {
  const KbUpdateCheckResult({
    required this.hasUpdate,
    required this.localVersion,
    this.remoteManifest,
    this.errorMessage,
  });

  final bool hasUpdate;
  final int localVersion;
  final KbManifest? remoteManifest;
  final String? errorMessage;
}
