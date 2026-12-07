enum ReferralCategory {
  hotline('hotline', 'Emergency Helpline'),
  legalAid('legal_aid', 'Legal Aid'),
  shelter('shelter', 'Safe Shelter'),
  policeGenderDesk('police_gender_desk', 'Police Gender Desk'),
  womensGroup('womens_group', "Women's Solidarity"),
  paralegal('paralegal', 'Probation & Paralegal'),
  counselling('counselling', 'Counselling');

  const ReferralCategory(this.storageKey, this.label);

  final String storageKey;
  final String label;

  static ReferralCategory fromStorageKey(String raw) {
    return switch (raw) {
      'hotline' => ReferralCategory.hotline,
      'legal_aid' => ReferralCategory.legalAid,
      'shelter' => ReferralCategory.shelter,
      'police_gender_desk' => ReferralCategory.policeGenderDesk,
      'womens_group' => ReferralCategory.womensGroup,
      'paralegal' => ReferralCategory.paralegal,
      'counselling' => ReferralCategory.counselling,
      _ => ReferralCategory.womensGroup,
    };
  }
}

/// A trusted Ugandan referral contact stored locally for offline access.
class ReferralService {
  const ReferralService({
    required this.id,
    required this.name,
    required this.category,
    required this.district,
    required this.region,
    required this.phone,
    required this.smsNumber,
    required this.address,
    required this.hours,
    required this.languages,
    required this.isFree,
    required this.notes,
    required this.verifiedAt,
    this.deleted = false,
  });

  final String id;
  final String name;
  final ReferralCategory category;
  final String district;
  final String region;
  final String phone;
  final String smsNumber;
  final String address;
  final String hours;
  final List<String> languages;
  final bool isFree;
  final String notes;
  final String verifiedAt;
  final bool deleted;

  factory ReferralService.fromJson(Map<String, dynamic> json) {
    final rawLangs = json['languages'];
    final langs = rawLangs is List
        ? rawLangs.map((e) => e.toString()).toList(growable: false)
        : rawLangs is String && rawLangs.isNotEmpty
            ? rawLangs.split(',').map((e) => e.trim()).toList(growable: false)
            : const <String>['English'];

    return ReferralService(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      category: ReferralCategory.fromStorageKey(
        json['category'] as String? ?? '',
      ),
      district: json['district'] as String? ?? 'National',
      region: json['region'] as String? ?? 'National',
      phone: json['phone'] as String? ?? '',
      smsNumber: json['sms_number'] as String? ?? '',
      address: json['address'] as String? ?? '',
      hours: json['hours'] as String? ?? '',
      languages: langs,
      isFree: json['is_free'] == true || json['is_free'] == 1,
      notes: json['notes'] as String? ?? '',
      verifiedAt: json['verified_at'] as String? ?? '',
      deleted: json['deleted'] == true || json['deleted'] == 1,
    );
  }
}
