import 'package:flutter/foundation.dart';

import '../../../../data/repositories/knowledge_repository.dart';
import '../../../../domain/models/referral_service.dart';

/// ViewModel for Ukweli's offline Ugandan support & referral directory.
class SupportViewModel extends ChangeNotifier {
  SupportViewModel({required this._knowledgeRepository});

  final KnowledgeRepository _knowledgeRepository;

  List<ReferralService> _referrals = const [];
  List<ReferralService> get referrals => _referrals;

  ReferralCategory? _selectedCategory;
  ReferralCategory? get selectedCategory => _selectedCategory;

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();
    try {
      _referrals = await _knowledgeRepository.getReferrals(
        category: _selectedCategory,
        searchQuery: _searchQuery,
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> selectCategory(ReferralCategory? category) async {
    _selectedCategory = category;
    await load();
  }

  Future<void> updateSearch(String query) async {
    _searchQuery = query;
    await load();
  }
}
