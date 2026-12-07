import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ukweli/data/services/dizione_phonemizer.dart';
import 'package:ukweli/data/services/tiny_voca_tts_service.dart';

void main() {
  late DizionePhonemizer phonemizer;

  setUpAll(() async {
    phonemizer = DizionePhonemizer();
    final config = await File('assets/tts/config.json').readAsString();
    final lexicon = await File('assets/tts/lexicon.tsv').readAsString();
    await phonemizer.initialize(
      configJsonOverride: config,
      lexiconTsvOverride: lexicon,
    );
  });

  test('phonemizes English and Ugandan terms into valid tiny-voca IDs', () {
    final utterances = phonemizer.phonemizeToUtterances(
      'Hello sister! Ukweli in Kampala explains MIFUMI 2015, PF3, and Sauti 116.',
    );

    expect(utterances, isNotEmpty);
    for (final u in utterances) {
      expect(u.tokens.first, 1); // <bos>
      expect(u.tokens.last, 2); // <eos>
      expect(u.tokens.length, u.stress.length);
      expect(u.tokens.length, lessThanOrEqualTo(512));
      expect(u.tokens.every((id) => id >= 0 && id < 76), isTrue);
      expect(u.stress.every((s) => s == 0 || s == 1 || s == 2), isTrue);
    }
  });

  test('encodePcm16Wav writes valid 24kHz mono RIFF/WAVE header', () {
    final wav = TinyVocaTtsService.encodePcm16Wav(
      [0.0, 0.5, -0.5, 1.2, -1.2],
      sampleRate: 24000,
    );

    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
    expect(wav.length, 44 + 5 * 2);
  });
}
