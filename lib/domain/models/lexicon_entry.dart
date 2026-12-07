/// A community-curated lexicon term bridging Ugandan languages and plain rights language.
class LexiconEntry {
  const LexiconEntry({
    required this.id,
    required this.term,
    required this.localTerms,
    required this.englishConcept,
    required this.livedMeaning,
    required this.synonyms,
    required this.updatedAt,
    this.deleted = false,
  });

  final String id;
  final String term;

  /// Language code ('lg', 'ach', 'nyn') -> local phrasing.
  final Map<String, String> localTerms;
  final String englishConcept;
  final String livedMeaning;
  final List<String> synonyms;
  final String updatedAt;
  final bool deleted;

  factory LexiconEntry.fromJson(Map<String, dynamic> json) {
    final rawLocal = json['local_terms'];
    final Map<String, String> parsedLocal = {};
    if (rawLocal is Map) {
      for (final entry in rawLocal.entries) {
        parsedLocal[entry.key.toString()] = entry.value.toString();
      }
    }

    final rawSynonyms = json['synonyms'];
    final synonyms = rawSynonyms is List
        ? rawSynonyms.map((e) => e.toString()).toList(growable: false)
        : rawSynonyms is String && rawSynonyms.isNotEmpty
            ? rawSynonyms.split(',').map((e) => e.trim()).toList(growable: false)
            : const <String>[];

    return LexiconEntry(
      id: json['id'] as String,
      term: json['term'] as String? ?? '',
      localTerms: parsedLocal,
      englishConcept: json['english_concept'] as String? ?? '',
      livedMeaning: json['lived_meaning'] as String? ?? '',
      synonyms: synonyms,
      updatedAt: json['updated_at'] as String? ?? '',
      deleted: json['deleted'] == true || json['deleted'] == 1,
    );
  }
}
