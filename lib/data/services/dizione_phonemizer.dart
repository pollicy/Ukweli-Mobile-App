import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/services.dart' show rootBundle;

/// Encoded phoneme sequence ready for `tiny-voca`'s `onnx/model.onnx`.
class PhonemeUtterance {
  const PhonemeUtterance({
    required this.tokens,
    required this.stress,
    required this.text,
  });

  /// `int64` phoneme IDs matching `assets/tts/config.json` (`<bos> ... <eos>`).
  final List<int> tokens;

  /// `int64` stress levels: `0` = none, `1` = primary (`ˈ`), `2` = secondary (`ˌ`).
  final List<int> stress;

  /// Original utterance text.
  final String text;
}

class _Phone {
  const _Phone(this.symbol, this.stress);
  final String symbol;
  final int stress;
}

/// Pure-Dart front-end compatible with `n4ze3m/dizione` and `n4ze3m/tiny-voca`.
///
/// Loads `assets/tts/config.json` (76-symbol IPA vocabulary) and
/// `assets/tts/lexicon.tsv` (124,926 pre-converted English pronunciations),
/// adds Ugandan & Ukweli domain overrides, normalizes numbers/dates/abbreviations,
/// applies morphology + sentence linking rules, and falls back to rule-based G2P
/// for unknown words so every utterance speaks smoothly 100% offline.
class DizionePhonemizer {
  DizionePhonemizer({
    this.configAssetPath = 'assets/tts/config.json',
    this.lexiconAssetPath = 'assets/tts/lexicon.tsv',
  });

  final String configAssetPath;
  final String lexiconAssetPath;

  bool _initialized = false;
  late Map<String, int> _vocab;
  final Map<String, String> _lexicon = {};

  static const int _bosId = 1;
  static const int _eosId = 2;
  static const int _spId = 3;
  static const int _maxTokensPerUtterance = 480;

  static const Set<String> _vowels = {
    'ə', 'ɐ', 'ɚ', 'ᵻ', 'ɪ', 'i', 'iː', 'ɛ', 'æ', 'ʌ', 'ɑː', 'ɔ', 'ɔː',
    'ʊ', 'uː', 'ɜː', 'eɪ', 'aɪ', 'ɔɪ', 'oʊ', 'aʊ', 'iə', 'oː', 'ɑːɹ',
    'ɔːɹ', 'oːɹ', 'ɪɹ', 'ɛɹ', 'ʊɹ', 'aɪɚ', 'aɪə', 'əl', 'n̩',
  };

  static const Map<String, String> _splitRhotic = {
    'ɑːɹ': 'ɑː',
    'ɔːɹ': 'ɔː',
    'oːɹ': 'oː',
    'ɪɹ': 'ɪ',
    'ɛɹ': 'ɛ',
    'ʊɹ': 'ʊ',
  };

  static const Set<String> _rhoticTail = {'ɚ', 'ɜː', 'aɪɚ'};

  /// Curated Ugandan names, institutions, and community terms in tiny-voca's
  /// exact 76-symbol IPA inventory.
  static const Map<String, String> _ugandaOverrides = {
    'ukweli': 'uː k w ˈɛ l i',
    'kampala': 'k ɑː m p ˈɑː l ə',
    'uganda': 'j uː ɡ ˈæ n d ə',
    'ugandan': 'j uː ɡ ˈæ n d ə n',
    'ugandans': 'j uː ɡ ˈæ n d ə n z',
    'luganda': 'l uː ɡ ˈɑː n d ə',
    'acholi': 'ɑː tʃ ˈoʊ l i',
    'runyankore': 'ɹ uː n j ɑː ŋ k ˈoː ɹ ɛ',
    'buganda': 'b uː ɡ ˈɑː n d ə',
    'ankole': 'ɑː ŋ k ˈoʊ l ɛ',
    'mifumi': 'm ɪ f ˈuː m i',
    'fida': 'f ˈiː d ə',
    'cedovip': 's ɛ d ˈoʊ v ɪ p',
    'uwonet': 'j uː w ˈoʊ n ɛ t',
    'laspnet': 'l ˈæ s p n ɛ t',
    'sauti': 's ɑː ˈuː t i',
    'pollicy': 'p ˈɑː l ᵻ s i',
    'kwanjula': 'k w ɑː n dʒ ˈuː l ə',
    'omutwalo': 'oʊ m uː t w ˈɑː l oʊ',
    'nyombo': 'n j ˈoʊ m b oʊ',
    'enjugano': 'ɛ n dʒ uː ɡ ˈɑː n oʊ',
    'okuhingira': 'oʊ k uː h ɪ ŋ ɡ ˈiː ɹ ə',
    'kibanja': 'k ɪ b ˈɑː n dʒ ə',
    'busuulu': 'b uː s ˈuː l uː',
    'matooke': 'm ə t ˈoʊ k ɛ',
    'gulu': 'ɡ ˈuː l uː',
    'mbarara': 'm b ɑː ɹ ˈɑː ɹ ə',
    'wakiso': 'w ɑː k ˈiː s oʊ',
    'tororo': 't oʊ ɹ ˈoː ɹ oʊ',
    'mbale': 'm b ˈɑː l ɛ',
    'jinja': 'dʒ ˈɪ n dʒ ə',
    'lira': 'l ˈiː ɹ ə',
    'arua': 'ɑː ɹ ˈuː ə',
    'soroti': 's oʊ ɹ ˈoʊ t i',
    'ntinda': 'n t ˈɪ n d ə',
    'kamwokya': 'k ɑː m w ˈoʊ tʃ ə',
    'kibuli': 'k ɪ b ˈuː l i',
    'ssenga': 's ˈɛ ŋ ɡ ə',
    'gumiikiriza': 'ɡ uː m iː k ɪ ɹ ˈiː z ə',
    'okukkiriza': 'oʊ k uː k ɪ ɹ ˈiː z ə',
    'eddembe': 'ɛ d ˈɛ m b ɛ',
    'ngom': 'ŋ ˈoʊ m',
    'kwaro': 'k w ˈɑː ɹ oʊ',
    'pf3': 'p ˌiː ɛ f θ ɹ ˈiː',
    'pf3a': 'p ˌiː ɛ f θ ɹ ˈiː ˈeɪ',
    'lc1': 'ɛ l s ˌiː w ˈʌ n',
    'cfpu': 's ˌiː ɛ f p ˌiː j ˈuː',
    'pswo': 'p ˌiː ɛ s d ˈʌ b əl j uː ˈoʊ',
    'gbv': 'dʒ ˌiː b ˌiː v ˈiː',
    'sgbv': 'ɛ s dʒ ˌiː b ˌiː v ˈiː',
    'pep': 'p ˈɛ p',
    'hiv': 'ˌeɪ tʃ ˌaɪ v ˈiː',
    'sti': 'ɛ s t ˌiː ˈaɪ',
    'rdc': 'ˌɑːɹ d ˌiː s ˈiː',
    'whatsapp': 'w ˈʌ t s æ p',
    'tiktok': 't ˈɪ k t ɑː k',
    'umeme': 'uː m ˈɛ m ɛ',
    'nwsc': 'ɛ n d ˈʌ b əl j uː ɛ s s ˈiː',
    'sd': 'ɛ s d ˈiː',
    'sim': 's ˈɪ m',
    'paralegal': 'p ˌæ ɹ ə l ˈiː ɡ əl',
    'paralegals': 'p ˌæ ɹ ə l ˈiː ɡ əl z',
    'counselling': 'k ˈaʊ n s əl ɪ ŋ',
    'counsellor': 'k ˈaʊ n s əl ɚ',
    'anonymised': 'ə n ˈɑː n ᵻ m aɪ z d',
    'recognises': 'ɹ ˈɛ k ə ɡ n aɪ z ᵻ z',
    'criminalise': 'k ɹ ˈɪ m ᵻ n əl aɪ z',
    'organisation': 'ˌɔːɹ ɡ ə n ᵻ z ˈeɪ ʃ ə n',
    'organisations': 'ˌɔːɹ ɡ ə n ᵻ z ˈeɪ ʃ ə n z',
    'centre': 's ˈɛ n t ɚ',
    'centres': 's ˈɛ n t ɚ z',
    'immunisation': 'ˌɪ m j ʊ n ᵻ z ˈeɪ ʃ ə n',
    'realised': 'ɹ ˈiː ə l aɪ z d',
    'neighbour': 'n ˈeɪ b ɚ',
    'rumours': 'ɹ ˈuː m ɚ z',
    'unadministered': 'ˌʌ n ə d m ˈɪ n ᵻ s t ɚ d',
  };

  static const Map<String, String> _letterNames = {
    'a': 'ˈeɪ',
    'b': 'b ˈiː',
    'c': 's ˈiː',
    'd': 'd ˈiː',
    'e': 'ˈiː',
    'f': 'ˈɛ f',
    'g': 'dʒ ˈiː',
    'h': 'ˈeɪ tʃ',
    'i': 'ˈaɪ',
    'j': 'dʒ ˈeɪ',
    'k': 'k ˈeɪ',
    'l': 'ˈɛ l',
    'm': 'ˈɛ m',
    'n': 'ˈɛ n',
    'o': 'ˈoʊ',
    'p': 'p ˈiː',
    'q': 'k j ˈuː',
    'r': 'ˈɑːɹ',
    's': 'ˈɛ s',
    't': 't ˈiː',
    'u': 'j ˈuː',
    'v': 'v ˈiː',
    'w': 'd ˈʌ b əl j uː',
    'x': 'ˈɛ k s',
    'y': 'w ˈaɪ',
    'z': 'z ˈiː',
  };

  static const Set<String> _weakFunctionWords = {
    'a', 'an', 'the', 'to', 'of', 'in', 'on', 'at', 'for', 'from', 'by',
    'with', 'and', 'or', 'but', 'as', 'if', 'is', 'are', 'was', 'were',
    'be', 'been', 'that', 'it', 'its', 'he', 'she', 'we', 'they', 'you',
    'her', 'his', 'our', 'your', 'their', 'can', 'will', 'would', 'should',
  };

  bool get isInitialized => _initialized;

  Future<void> initialize({
    String? configJsonOverride,
    String? lexiconTsvOverride,
  }) async {
    if (_initialized) return;

    final configRaw =
        configJsonOverride ?? await rootBundle.loadString(configAssetPath);
    final config = jsonDecode(configRaw) as Map<String, dynamic>;
    final rawVocab = config['vocab'] as Map<String, dynamic>;
    _vocab = {
      for (final e in rawVocab.entries) e.key: (e.value as num).toInt(),
    };

    final tsv =
        lexiconTsvOverride ?? await rootBundle.loadString(lexiconAssetPath);
    final parsed = await Isolate.run(() => _parseLexiconTsv(tsv));
    _lexicon.addAll(parsed);

    _initialized = true;
  }

  static Map<String, String> _parseLexiconTsv(String tsv) {
    final map = <String, String>{};
    for (final line in const LineSplitter().convert(tsv)) {
      if (line.isEmpty) continue;
      final tab = line.indexOf('\t');
      if (tab <= 0) continue;
      map[line.substring(0, tab)] = line.substring(tab + 1);
    }
    return map;
  }

  /// Splits [text] into clean, spoken-length utterances (< 480 phoneme tokens)
  /// ready to feed directly into `tiny-voca`'s ONNX inference session.
  List<PhonemeUtterance> phonemizeToUtterances(String text) {
    assert(_initialized, 'Call initialize() before phonemizeToUtterances().');
    final normalized = _normalizeText(text);
    final sentences = _splitSentences(normalized);
    final utterances = <PhonemeUtterance>[];

    for (final sentence in sentences) {
      final clean = sentence.trim();
      if (clean.isEmpty) continue;
      final ensured = RegExp(r'[.?!…]$').hasMatch(clean) ? clean : '$clean.';
      final encoded = _encodeUtterance(ensured);
      if (encoded != null && encoded.tokens.length > 3) {
        utterances.add(encoded);
      }
    }
    return utterances;
  }

  PhonemeUtterance? _encodeUtterance(String sentence) {
    final tokens = <int>[_bosId];
    final stress = <int>[0];

    final tokenRegex = RegExp(r"[A-Za-z][A-Za-z']*|[.,?!;:—…()]");
    final matches = tokenRegex.allMatches(sentence).toList();
    if (matches.isEmpty) return null;

    // Group words into clauses separated by punctuation so sentence linking works.
    final clauseWords = <({String raw, List<_Phone> phones})>[];

    void flushClause() {
      if (clauseWords.isEmpty) return;
      _applyClauseRules(clauseWords);
      for (var i = 0; i < clauseWords.length; i++) {
        if (tokens.length > 1 && tokens.last != _spId && !_isOpenPunct(tokens.last)) {
          tokens.add(_spId);
          stress.add(0);
        }
        for (final phone in clauseWords[i].phones) {
          final id = _vocab[phone.symbol];
          if (id == null) continue;
          if (tokens.length >= _maxTokensPerUtterance - 2) break;
          tokens.add(id);
          stress.add(phone.stress);
        }
      }
      clauseWords.clear();
    }

    for (final m in matches) {
      final tok = m.group(0)!;
      if (RegExp(r'^[.,?!;:—…()]$').hasMatch(tok)) {
        flushClause();
        final id = _vocab[tok];
        if (id != null && tokens.length < _maxTokensPerUtterance - 1) {
          tokens.add(id);
          stress.add(0);
        }
      } else {
        final lower = tok.toLowerCase();
        final phones = _lookupWord(lower);
        if (phones.isNotEmpty) {
          clauseWords.add((raw: lower, phones: phones));
        }
      }
    }
    flushClause();

    // Ensure utterance ends with punctuation before <eos> so tiny-voca does
    // not clip the final word.
    final lastId = tokens.last;
    final dotId = _vocab['.'] ?? 6;
    final qId = _vocab['?'] ?? 7;
    final exclId = _vocab['!'] ?? 8;
    if (lastId != dotId && lastId != qId && lastId != exclId) {
      tokens.add(dotId);
      stress.add(0);
    }

    tokens.add(_eosId);
    stress.add(0);
    return PhonemeUtterance(tokens: tokens, stress: stress, text: sentence);
  }

  bool _isOpenPunct(int id) => id == (_vocab['('] ?? -1) || id == (_vocab['"'] ?? -1);

  void _applyClauseRules(List<({String raw, List<_Phone> phones})> words) {
    // Unstress weak function words except at the very end of a clause.
    for (var i = 0; i < words.length; i++) {
      final w = words[i];
      if (_weakFunctionWords.contains(w.raw) && i < words.length - 1) {
        words[i] = (
          raw: w.raw,
          phones: w.phones.map((p) => _Phone(p.symbol, 0)).toList(),
        );
      }
    }

    // Ensure the clause has at least one primary stress.
    final hasStress = words.any((w) => w.phones.any((p) => p.stress == 1));
    if (!hasStress && words.isNotEmpty) {
      final last = words.last;
      final promoted = _promote(last.phones);
      words[words.length - 1] = (raw: last.raw, phones: promoted);
    }

    // Word-boundary rules: "the"/"to" before vowel, linking r.
    for (var i = 0; i < words.length - 1; i++) {
      final curr = words[i];
      final next = words[i + 1];
      if (curr.phones.isEmpty || next.phones.isEmpty) continue;
      if (!_vowels.contains(next.phones.first.symbol)) continue;

      final last = curr.phones.last;
      if (curr.raw == 'the' && last.symbol == 'ə') {
        final updated = [...curr.phones]..[curr.phones.length - 1] = _Phone('ɪ', last.stress);
        words[i] = (raw: curr.raw, phones: updated);
      } else if (curr.raw == 'to' && last.symbol == 'ə') {
        final updated = [...curr.phones]..[curr.phones.length - 1] = _Phone('ʊ', last.stress);
        words[i] = (raw: curr.raw, phones: updated);
      } else if (_splitRhotic.containsKey(last.symbol)) {
        final updated = [
          ...curr.phones.sublist(0, curr.phones.length - 1),
          _Phone(_splitRhotic[last.symbol]!, last.stress),
          const _Phone('ɹ', 0),
        ];
        words[i] = (raw: curr.raw, phones: updated);
      } else if (_rhoticTail.contains(last.symbol)) {
        words[i] = (raw: curr.raw, phones: [...curr.phones, const _Phone('ɹ', 0)]);
      }
    }
  }

  List<_Phone> _lookupWord(String word) {
    final override = _ugandaOverrides[word];
    if (override != null) return _parsePhoneString(override);

    final direct = _lexicon[word];
    if (direct != null) return _parsePhoneString(direct);

    // Strip possessive 's
    if (word.endsWith("'s") && word.length > 2) {
      final stem = _lookupKnownOnly(word.substring(0, word.length - 2));
      if (stem != null) return _addPlural(stem);
    }

    // Simple regular suffixes: -s, -es, -ed, -ing, -ly
    if (word.endsWith('s') && word.length > 3) {
      final stem = _lookupKnownOnly(word.substring(0, word.length - 1));
      if (stem != null) return _addPlural(stem);
    }
    if (word.endsWith('es') && word.length > 4) {
      final stem = _lookupKnownOnly(word.substring(0, word.length - 2));
      if (stem != null) return _addPlural(stem);
    }
    if (word.endsWith('ed') && word.length > 4) {
      final stem = _lookupKnownOnly(word.substring(0, word.length - 2)) ??
          _lookupKnownOnly(word.substring(0, word.length - 1));
      if (stem != null) return _addPast(stem);
    }
    if (word.endsWith('ing') && word.length > 5) {
      final stem = _lookupKnownOnly(word.substring(0, word.length - 3)) ??
          _lookupKnownOnly('${word.substring(0, word.length - 3)}e');
      if (stem != null) {
        return [...stem, const _Phone('ɪ', 0), const _Phone('ŋ', 0)];
      }
    }
    if (word.endsWith('ly') && word.length > 4) {
      final stem = _lookupKnownOnly(word.substring(0, word.length - 2));
      if (stem != null) {
        return [...stem, const _Phone('l', 0), const _Phone('i', 0)];
      }
    }

    // Fallback: rule-based English G2P (or spell acronyms <= 4 chars without vowels)
    if (word.length <= 4 && !RegExp(r'[aeiouy]').hasMatch(word)) {
      return _spellLetters(word);
    }
    return _fallbackG2p(word);
  }

  List<_Phone>? _lookupKnownOnly(String word) {
    final override = _ugandaOverrides[word];
    if (override != null) return _parsePhoneString(override);
    final direct = _lexicon[word];
    if (direct != null) return _parsePhoneString(direct);
    return null;
  }

  List<_Phone> _parsePhoneString(String raw) {
    final out = <_Phone>[];
    for (final unit in raw.split(' ')) {
      if (unit.isEmpty) continue;
      int s = 0;
      String sym = unit;
      if (unit.startsWith('ˈ')) {
        s = 1;
        sym = unit.substring(1);
      } else if (unit.startsWith('ˌ')) {
        s = 2;
        sym = unit.substring(1);
      }
      if (_vocab.containsKey(sym)) {
        out.add(_Phone(sym, s));
      }
    }
    return out;
  }

  List<_Phone> _addPlural(List<_Phone> stem) {
    if (stem.isEmpty) return stem;
    final last = stem.last.symbol;
    if (const {'s', 'z', 'ʃ', 'ʒ', 'tʃ', 'dʒ'}.contains(last)) {
      return [...stem, const _Phone('ᵻ', 0), const _Phone('z', 0)];
    }
    if (const {'p', 't', 'k', 'f', 'θ'}.contains(last)) {
      return [...stem, const _Phone('s', 0)];
    }
    return [...stem, const _Phone('z', 0)];
  }

  List<_Phone> _addPast(List<_Phone> stem) {
    if (stem.isEmpty) return stem;
    final last = stem.last.symbol;
    if (last == 't' || last == 'd' || last == 'ɾ') {
      return [...stem, const _Phone('ᵻ', 0), const _Phone('d', 0)];
    }
    if (const {'p', 'k', 'f', 's', 'ʃ', 'tʃ', 'θ'}.contains(last)) {
      return [...stem, const _Phone('t', 0)];
    }
    return [...stem, const _Phone('d', 0)];
  }

  List<_Phone> _spellLetters(String word) {
    final out = <_Phone>[];
    final letters = word.split('').where(_letterNames.containsKey).toList();
    for (var i = 0; i < letters.length; i++) {
      final phones = _parsePhoneString(_letterNames[letters[i]]!);
      for (final p in phones) {
        final stress = p.stress == 1 && i < letters.length - 1 ? 2 : p.stress;
        out.add(_Phone(p.symbol, stress));
      }
    }
    return out;
  }

  /// Lightweight deterministic grapheme-to-phoneme fallback for rare OOV words.
  List<_Phone> _fallbackG2p(String word) {
    final out = <_Phone>[];
    final clean = word.replaceAll("'", '');
    var i = 0;
    while (i < clean.length) {
      final rem = clean.substring(i);
      if (rem.startsWith('tion')) {
        out.addAll(const [_Phone('ʃ', 0), _Phone('ə', 0), _Phone('n', 0)]);
        i += 4;
      } else if (rem.startsWith('sh')) {
        out.add(const _Phone('ʃ', 0));
        i += 2;
      } else if (rem.startsWith('ch')) {
        out.add(const _Phone('tʃ', 0));
        i += 2;
      } else if (rem.startsWith('th')) {
        out.add(const _Phone('θ', 0));
        i += 2;
      } else if (rem.startsWith('ng')) {
        out.add(const _Phone('ŋ', 0));
        i += 2;
      } else if (rem.startsWith('ph')) {
        out.add(const _Phone('f', 0));
        i += 2;
      } else if (rem.startsWith('oo')) {
        out.add(const _Phone('uː', 0));
        i += 2;
      } else if (rem.startsWith('ee') || rem.startsWith('ea')) {
        out.add(const _Phone('iː', 0));
        i += 2;
      } else if (rem.startsWith('ai') || rem.startsWith('ay')) {
        out.add(const _Phone('eɪ', 0));
        i += 2;
      } else if (rem.startsWith('ou') || rem.startsWith('ow')) {
        out.add(const _Phone('aʊ', 0));
        i += 2;
      } else if (rem.startsWith('oa')) {
        out.add(const _Phone('oʊ', 0));
        i += 2;
      } else {
        final c = clean[i];
        final mapped = switch (c) {
          'a' => const _Phone('ɑː', 0),
          'b' => const _Phone('b', 0),
          'c' => const _Phone('k', 0),
          'd' => const _Phone('d', 0),
          'e' => i == clean.length - 1 && clean.length > 2
              ? null
              : const _Phone('ɛ', 0),
          'f' => const _Phone('f', 0),
          'g' => const _Phone('ɡ', 0),
          'h' => const _Phone('h', 0),
          'i' => const _Phone('ɪ', 0),
          'j' => const _Phone('dʒ', 0),
          'k' => const _Phone('k', 0),
          'l' => const _Phone('l', 0),
          'm' => const _Phone('m', 0),
          'n' => const _Phone('n', 0),
          'o' => const _Phone('oʊ', 0),
          'p' => const _Phone('p', 0),
          'q' => const _Phone('k', 0),
          'r' => const _Phone('ɹ', 0),
          's' => const _Phone('s', 0),
          't' => const _Phone('t', 0),
          'u' => const _Phone('uː', 0),
          'v' => const _Phone('v', 0),
          'w' => const _Phone('w', 0),
          'x' => const _Phone('k', 0),
          'y' => i == clean.length - 1
              ? const _Phone('i', 0)
              : const _Phone('j', 0),
          'z' => const _Phone('z', 0),
          _ => null,
        };
        if (mapped != null) out.add(mapped);
        i += 1;
      }
    }
    return _promote(out);
  }

  List<_Phone> _promote(List<_Phone> phones) {
    if (phones.any((p) => p.stress == 1)) return phones;
    final idx = phones.indexWhere((p) => _vowels.contains(p.symbol));
    if (idx < 0) return phones;
    return [
      for (var i = 0; i < phones.length; i++)
        i == idx ? _Phone(phones[i].symbol, 1) : phones[i],
    ];
  }

  /// Normalizes English prose, Ugandan phone numbers, years, percentages, and
  /// legal abbreviations into natural spoken words.
  String _normalizeText(String input) {
    var t = input
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .replaceAll('–', ' to ')
        .replaceAll('—', ', ')
        .replaceAll('&', ' and ');

    // Common legal & Ugandan abbreviations
    t = t
        .replaceAll(RegExp(r'\bArt\.\s*(\d+)', caseSensitive: false), r'Article $1')
        .replaceAll(RegExp(r'\bArts\.\s*', caseSensitive: false), 'Articles ')
        .replaceAll(RegExp(r'\bs\.(\d+)\b', caseSensitive: false), r'section $1')
        .replaceAll(RegExp(r'\bCap\.?\s*(\d+)', caseSensitive: false), r'chapter $1')
        .replaceAll(RegExp(r'\bNo\.\s*(\d+)', caseSensitive: false), r'number $1')
        .replaceAll(RegExp(r'\bv\.\s+'), 'versus ')
        .replaceAll(RegExp(r'\bMon\s+to\s+Fri\b'), 'Monday to Friday')
        .replaceAll(RegExp(r'\b24/7\b'), 'twenty four seven')
        .replaceAll(RegExp(r'\bUGX\b', caseSensitive: false), 'Uganda shillings');

    // Phone numbers: +256 ... or 0800 ... -> digit by digit
    t = t.replaceAllMapped(
      RegExp(r'(\+?\d[\d\s-]{6,}\d)'),
      (m) => _speakDigits(m.group(0)!),
    );

    // Emergency shortcodes: 116, 999, 112
    t = t.replaceAllMapped(
      RegExp(r'\b(116|999|112)\b'),
      (m) => _speakDigits(m.group(0)!),
    );

    // Percentages: 20% -> twenty percent
    t = t.replaceAllMapped(
      RegExp(r'(\d+)%'),
      (m) => '${_intToWords(int.parse(m.group(1)!))} percent',
    );

    // Years 1900-2099
    t = t.replaceAllMapped(RegExp(r'\b(19|20)(\d{2})\b'), (m) {
      final hi = int.parse(m.group(1)!);
      final lo = int.parse(m.group(2)!);
      if (lo == 0) return '${_intToWords(hi)} hundred';
      if (lo < 10) return '${_intToWords(hi)} oh ${_intToWords(lo)}';
      return '${_intToWords(hi)} ${_intToWords(lo)}';
    });

    // Standalone integers up to 9999
    t = t.replaceAllMapped(RegExp(r'\b(\d{1,4})\b'), (m) {
      final value = int.tryParse(m.group(1)!);
      return value == null ? m.group(0)! : _intToWords(value);
    });

    // Hyphens between words -> spaces
    t = t.replaceAllMapped(
      RegExp(r'([A-Za-z])-([A-Za-z])'),
      (m) => '${m.group(1)} ${m.group(2)}',
    );

    return t.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  List<String> _splitSentences(String text) {
    final raw = text.split(RegExp(r'(?<=[.?!])\s+'));
    final result = <String>[];
    for (final s in raw) {
      if (s.length <= 220) {
        result.add(s);
      } else {
        // Split very long sentences at commas/semicolons so tiny-voca stays crisp.
        final parts = s.split(RegExp(r'(?<=[,;])\s+'));
        final buf = StringBuffer();
        for (final part in parts) {
          if (buf.length + part.length > 200 && buf.isNotEmpty) {
            result.add(buf.toString().trim());
            buf.clear();
          }
          if (buf.isNotEmpty) buf.write(' ');
          buf.write(part);
        }
        if (buf.isNotEmpty) result.add(buf.toString().trim());
      }
    }
    return result;
  }

  String _speakDigits(String raw) {
    const names = {
      '0': 'oh',
      '1': 'one',
      '2': 'two',
      '3': 'three',
      '4': 'four',
      '5': 'five',
      '6': 'six',
      '7': 'seven',
      '8': 'eight',
      '9': 'nine',
      '+': 'plus',
    };
    final out = <String>[];
    for (var i = 0; i < raw.length; i++) {
      final w = names[raw[i]];
      if (w != null) out.add(w);
    }
    return out.join(' ');
  }

  String _intToWords(int n) {
    if (n == 0) return 'zero';
    const ones = [
      '', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight',
      'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen',
      'sixteen', 'seventeen', 'eighteen', 'nineteen',
    ];
    const tens = [
      '', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy',
      'eighty', 'ninety',
    ];
    if (n < 20) return ones[n];
    if (n < 100) {
      final rem = n % 10;
      return rem == 0 ? tens[n ~/ 10] : '${tens[n ~/ 10]} ${ones[rem]}';
    }
    if (n < 1000) {
      final rem = n % 100;
      final head = '${ones[n ~/ 100]} hundred';
      return rem == 0 ? head : '$head ${_intToWords(rem)}';
    }
    final rem = n % 1000;
    final head = '${_intToWords(n ~/ 1000)} thousand';
    return rem == 0 ? head : '$head ${_intToWords(rem)}';
  }
}
