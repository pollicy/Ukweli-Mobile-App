/// Languages supported by Ukweli's roadmap.
/// English voice + chat is active in v1; Luganda, Acholi & Runyankore have
/// lexicon hooks ready for Sunbird AI speech + community translations.
enum AppLanguage {
  english('en', 'English', 'English', isVoiceActive: true),
  luganda('lg', 'Luganda', 'Oluganda', isVoiceActive: false),
  acholi('ach', 'Acholi', 'Luo / Acholi', isVoiceActive: false),
  runyankore('nyn', 'Runyankore', 'Runyankore', isVoiceActive: false);

  const AppLanguage(
    this.code,
    this.englishName,
    this.nativeName, {
    required this.isVoiceActive,
  });

  final String code;
  final String englishName;
  final String nativeName;
  final bool isVoiceActive;

  static AppLanguage fromCode(String code) {
    return switch (code) {
      'lg' => AppLanguage.luganda,
      'ach' => AppLanguage.acholi,
      'nyn' => AppLanguage.runyankore,
      _ => AppLanguage.english,
    };
  }
}
