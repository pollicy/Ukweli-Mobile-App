import 'package:flutter/foundation.dart';

import '../../../../data/repositories/knowledge_repository.dart';
import '../../../../data/repositories/preferences_repository.dart';
import '../../../../data/services/tiny_voca_tts_service.dart';
import '../../../../domain/models/knowledge_chunk.dart';
import '../../../../domain/models/lexicon_entry.dart';

/// ViewModel for browsing Ukweli's offline 3-pillar Community Library and
/// multilingual Lexicon, with `tiny-voca` voice reading on every entry.
class LibraryViewModel extends ChangeNotifier {
  LibraryViewModel({
    required this._knowledgeRepository,
    required this._ttsService,
    required this._preferencesRepository,
  });

  final KnowledgeRepository _knowledgeRepository;
  final TinyVocaTtsService _ttsService;
  final PreferencesRepository _preferencesRepository;

  TinyVocaTtsService get ttsService => _ttsService;

  List<KnowledgeChunk> _chunks = const [];
  List<KnowledgeChunk> get chunks => _chunks;

  List<LexiconEntry> _lexicon = const [];
  List<LexiconEntry> get lexicon => _lexicon;

  KnowledgePillar? _selectedPillar;
  KnowledgePillar? get selectedPillar => _selectedPillar;

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();
    try {
      final allChunks =
          await _knowledgeRepository.getAllChunks(pillar: _selectedPillar);
      final allLexicon = await _knowledgeRepository.getAllLexicon();
      final q = _searchQuery.trim().toLowerCase();

      if (q.isEmpty) {
        _chunks = allChunks;
        _lexicon = allLexicon;
      } else {
        _chunks = allChunks.where((c) {
          final hay =
              '${c.title} ${c.plainSummary} ${c.body} ${c.topicTags.join(' ')} ${c.region}'
                  .toLowerCase();
          return hay.contains(q);
        }).toList(growable: false);

        _lexicon = allLexicon.where((l) {
          final hay =
              '${l.term} ${l.englishConcept} ${l.livedMeaning} ${l.synonyms.join(' ')} ${l.localTerms.values.join(' ')}'
                  .toLowerCase();
          return hay.contains(q);
        }).toList(growable: false);
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> selectPillar(KnowledgePillar? pillar) async {
    _selectedPillar = pillar;
    await load();
  }

  Future<void> updateSearch(String query) async {
    _searchQuery = query;
    await load();
  }

  Future<void> listenToChunk(KnowledgeChunk chunk) async {
    final voice = await _preferencesRepository.getTtsVoice();
    final speed = await _preferencesRepository.getTtsSpeed();
    await _ttsService.speak(
      itemId: chunk.id,
      text: '${chunk.title}. ${chunk.plainSummary} ${chunk.body}',
      voiceId: voice,
      speed: speed,
    );
  }

  Future<void> listenToLexicon(LexiconEntry entry) async {
    final voice = await _preferencesRepository.getTtsVoice();
    final speed = await _preferencesRepository.getTtsSpeed();
    await _ttsService.speak(
      itemId: entry.id,
      text: '${entry.term}. ${entry.englishConcept}. ${entry.livedMeaning}',
      voiceId: voice,
      speed: speed,
    );
  }
}
