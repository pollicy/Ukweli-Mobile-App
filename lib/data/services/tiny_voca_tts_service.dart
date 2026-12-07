import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import 'dizione_phonemizer.dart';

enum TtsStatus { idle, loadingModel, synthesizing, speaking, error }

class TtsPlaybackState {
  const TtsPlaybackState({
    required this.status,
    this.activeItemId,
    this.errorMessage,
    this.voiceId = 'F2',
  });

  final TtsStatus status;
  final String? activeItemId;
  final String? errorMessage;
  final String voiceId;

  bool get isBusy =>
      status == TtsStatus.loadingModel ||
      status == TtsStatus.synthesizing ||
      status == TtsStatus.speaking;

  bool isActiveFor(String id) => activeItemId == id && isBusy;
}

/// Offline English neural TTS powered by bundled `n4ze3m/tiny-voca`
/// (`assets/tts/model.onnx`, 4.5M params, 24 kHz mono, Apache-2.0) +
/// [DizionePhonemizer].
class TinyVocaTtsService {
  TinyVocaTtsService({
    DizionePhonemizer? phonemizer,
    AudioPlayer? audioPlayer,
  })  : _phonemizer = phonemizer ?? DizionePhonemizer(),
        _player = audioPlayer;

  static const String _modelAssetPath = 'assets/tts/model.onnx';
  static const int sampleRate = 24000;
  static const int _pauseSamplesBetweenSentences = 4320; // 180 ms at 24 kHz

  final DizionePhonemizer _phonemizer;
  AudioPlayer? _player;
  StreamSubscription<void>? _playerCompleteSub;

  AudioPlayer _ensurePlayer() {
    if (_player != null) return _player!;
    final p = AudioPlayer();
    _playerCompleteSub = p.onPlayerComplete.listen((_) {
      _state.value = TtsPlaybackState(
        status: TtsStatus.idle,
        voiceId: _state.value.voiceId,
      );
    });
    _player = p;
    return p;
  }

  final ValueNotifier<TtsPlaybackState> _state = ValueNotifier(
    const TtsPlaybackState(status: TtsStatus.idle),
  );
  ValueListenable<TtsPlaybackState> get state => _state;

  OrtSession? _session;
  int _generationToken = 0;

  bool get isModelLoaded => _session != null && _phonemizer.isInitialized;

  /// Loads `dizione` lexicon and creates the `tiny-voca` ONNX Runtime session.
  Future<void> ensureInitialized() async {
    if (isModelLoaded) return;
    await _phonemizer.initialize();
    final ort = OnnxRuntime();
    _session = await ort.createSessionFromAsset(_modelAssetPath);
  }

  /// Synthesizes [text] completely offline using `tiny-voca` and plays it.
  ///
  /// [voiceId] is `'F2'` (female, default) or `'M2'` (male).
  Future<void> speak({
    required String itemId,
    required String text,
    String voiceId = 'F2',
    double speed = 0.96,
  }) async {
    final token = ++_generationToken;
    await _player?.stop();

    _state.value = TtsPlaybackState(
      status: isModelLoaded ? TtsStatus.synthesizing : TtsStatus.loadingModel,
      activeItemId: itemId,
      voiceId: voiceId,
    );

    try {
      await ensureInitialized();
      if (token != _generationToken) return;

      _state.value = TtsPlaybackState(
        status: TtsStatus.synthesizing,
        activeItemId: itemId,
        voiceId: voiceId,
      );

      final wavBytes = await synthesizeToWavBytes(
        text,
        voiceId: voiceId,
        speed: speed,
      );
      if (token != _generationToken) return;

      if (wavBytes == null) {
        _state.value = TtsPlaybackState(
          status: TtsStatus.idle,
          voiceId: voiceId,
        );
        return;
      }

      _state.value = TtsPlaybackState(
        status: TtsStatus.speaking,
        activeItemId: itemId,
        voiceId: voiceId,
      );
      await _ensurePlayer().play(BytesSource(wavBytes, mimeType: 'audio/wav'));
    } catch (e) {
      if (token != _generationToken) return;
      _state.value = TtsPlaybackState(
        status: TtsStatus.error,
        activeItemId: itemId,
        voiceId: voiceId,
        errorMessage: 'Offline voice synthesis failed: $e',
      );
    }
  }

  /// Runs ONNX inference sentence by sentence, normalizes peak amplitude <= 0.99,
  /// and encodes a 24 kHz 16-bit mono PCM WAV buffer.
  Future<Uint8List?> synthesizeToWavBytes(
    String text, {
    String voiceId = 'F2',
    double speed = 0.96,
  }) async {
    await ensureInitialized();
    final session = _session!;
    final utterances = _phonemizer.phonemizeToUtterances(text);
    if (utterances.isEmpty) return null;

    final voiceIdx = voiceId == 'M2' ? 1 : 0;
    final allSamples = <double>[];

    for (var u = 0; u < utterances.length; u++) {
      final utterance = utterances[u];
      final n = utterance.tokens.length;

      final tokensVal = await OrtValue.fromList(
        Int64List.fromList(utterance.tokens),
        [1, n],
      );
      final stressVal = await OrtValue.fromList(
        Int64List.fromList(utterance.stress),
        [1, n],
      );
      final voiceVal = await OrtValue.fromList(
        Int64List.fromList([voiceIdx]),
        [1],
      );
      final speedVal = await OrtValue.fromList(
        Float32List.fromList([speed]),
        [1],
      );
      final pitchShiftVal = await OrtValue.fromList(
        Float32List.fromList([0.0]),
        [1],
      );
      final pitchRangeVal = await OrtValue.fromList(
        Float32List.fromList([1.0]),
        [1],
      );

      Map<String, OrtValue>? outputs;
      try {
        outputs = await session.run({
          'tokens': tokensVal,
          'stress': stressVal,
          'voice': voiceVal,
          'speed': speedVal,
          'pitch_shift': pitchShiftVal,
          'pitch_range': pitchRangeVal,
        });

        final audioTensor = outputs['audio'];
        if (audioTensor != null) {
          final flat = await audioTensor.asFlattenedList();
          double maxAbs = 0.0;
          final chunk = List<double>.filled(flat.length, 0.0);
          for (var i = 0; i < flat.length; i++) {
            final v = (flat[i] as num).toDouble();
            chunk[i] = v;
            final a = v.abs();
            if (a > maxAbs) maxAbs = a;
          }
          // Per tiny-voca spec: model can peak slightly above 1.0 (~1 in 20
          // sentences), so scale down cleanly before 16-bit PCM encoding.
          final gain = maxAbs > 0.99 ? 0.99 / maxAbs : 1.0;
          for (var i = 0; i < chunk.length; i++) {
            allSamples.add(chunk[i] * gain);
          }
          if (u < utterances.length - 1) {
            for (var p = 0; p < _pauseSamplesBetweenSentences; p++) {
              allSamples.add(0.0);
            }
          }
        }
      } finally {
        await tokensVal.dispose();
        await stressVal.dispose();
        await voiceVal.dispose();
        await speedVal.dispose();
        await pitchShiftVal.dispose();
        await pitchRangeVal.dispose();
        if (outputs != null) {
          for (final v in outputs.values) {
            await v.dispose();
          }
        }
      }
    }

    if (allSamples.isEmpty) return null;
    return encodePcm16Wav(allSamples, sampleRate: sampleRate);
  }

  Future<void> stop() async {
    _generationToken++;
    await _player?.stop();
    _state.value = TtsPlaybackState(
      status: TtsStatus.idle,
      voiceId: _state.value.voiceId,
    );
  }

  Future<void> dispose() async {
    await stop();
    await _playerCompleteSub?.cancel();
    await _player?.dispose();
    _player = null;
    await _session?.close();
    _session = null;
    _state.dispose();
  }

  /// Encodes normalized `[-1.0, 1.0]` mono float samples into a standard WAV file.
  static Uint8List encodePcm16Wav(
    List<double> samples, {
    int sampleRate = 24000,
  }) {
    final dataLength = samples.length * 2;
    final byteData = ByteData(44 + dataLength);

    void writeAscii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        byteData.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    byteData.setUint32(4, 36 + dataLength, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little); // PCM header size
    byteData.setUint16(20, 1, Endian.little); // Linear PCM
    byteData.setUint16(22, 1, Endian.little); // Mono
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little); // Byte rate
    byteData.setUint16(32, 2, Endian.little); // Block align
    byteData.setUint16(34, 16, Endian.little); // Bits per sample
    writeAscii(36, 'data');
    byteData.setUint32(40, dataLength, Endian.little);

    for (var i = 0; i < samples.length; i++) {
      final clamped = math.max(-1.0, math.min(1.0, samples[i]));
      final pcm = (clamped * 32767.0).round().clamp(-32768, 32767);
      byteData.setInt16(44 + i * 2, pcm, Endian.little);
    }
    return byteData.buffer.asUint8List();
  }
}
