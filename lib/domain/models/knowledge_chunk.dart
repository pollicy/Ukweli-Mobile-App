/// The three equal pillars of Ukweli's community-grounded knowledge base.
enum KnowledgePillar {
  statutoryLaw('statutory_law', 'Ugandan Law', 'What the law says'),
  customaryPractice(
    'customary_practice',
    'Customary Reality',
    'How it works on the ground',
  ),
  womensStory(
    'womens_story',
    "Women's Stories",
    'Sisters who have been there',
  );

  const KnowledgePillar(this.storageKey, this.shortLabel, this.subtitle);

  final String storageKey;
  final String shortLabel;
  final String subtitle;

  static KnowledgePillar fromStorageKey(String raw) {
    return switch (raw) {
      'statutory_law' => KnowledgePillar.statutoryLaw,
      'customary_practice' => KnowledgePillar.customaryPractice,
      'womens_story' => KnowledgePillar.womensStory,
      _ => KnowledgePillar.customaryPractice,
    };
  }
}

/// A single unit of community-verified knowledge stored in Ukweli's offline DB.
class KnowledgeChunk {
  const KnowledgeChunk({
    required this.id,
    required this.pillar,
    required this.language,
    required this.title,
    required this.plainSummary,
    required this.body,
    required this.topicTags,
    required this.region,
    required this.sourceAttribution,
    required this.consentStatus,
    required this.updatedAt,
    this.deleted = false,
  });

  final String id;
  final KnowledgePillar pillar;
  final String language;
  final String title;
  final String plainSummary;
  final String body;
  final List<String> topicTags;
  final String region;
  final String sourceAttribution;
  final String consentStatus;
  final String updatedAt;
  final bool deleted;

  factory KnowledgeChunk.fromJson(Map<String, dynamic> json) {
    final rawTags = json['topic_tags'];
    final tags = rawTags is List
        ? rawTags.map((e) => e.toString()).toList(growable: false)
        : rawTags is String && rawTags.isNotEmpty
            ? rawTags.split(',').map((e) => e.trim()).toList(growable: false)
            : const <String>[];

    return KnowledgeChunk(
      id: json['id'] as String,
      pillar: KnowledgePillar.fromStorageKey(json['pillar'] as String? ?? ''),
      language: json['language'] as String? ?? 'en',
      title: json['title'] as String? ?? '',
      plainSummary: json['plain_summary'] as String? ?? '',
      body: json['body'] as String? ?? '',
      topicTags: tags,
      region: json['region'] as String? ?? 'National',
      sourceAttribution: json['source_attribution'] as String? ?? '',
      consentStatus: json['consent_status'] as String? ?? 'community_reviewed',
      updatedAt: json['updated_at'] as String? ?? '',
      deleted: json['deleted'] == true || json['deleted'] == 1,
    );
  }

  Map<String, dynamic> toDbMap() {
    return {
      'id': id,
      'pillar': pillar.storageKey,
      'language': language,
      'title': title,
      'plain_summary': plainSummary,
      'body': body,
      'topic_tags': topicTags.join(', '),
      'region': region,
      'source_attribution': sourceAttribution,
      'consent_status': consentStatus,
      'updated_at': updatedAt,
    };
  }
}
