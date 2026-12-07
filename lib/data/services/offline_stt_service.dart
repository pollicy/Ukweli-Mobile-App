import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

enum SttModelStatus { notInstalled, downloading, ready, error }

enum SttListeningState { idle, recording, transcribing }

class SttState {
  const SttState({
    required this.modelStatus,
    required this.listeningState,
    this.downloadPercent = 0,
    this.amplitude = 0.0,
    this.statusMessage = '',
    this.errorMessage,
  });

  final SttModelStatus modelStatus;
  final SttListeningState listeningState;
  final int downloadPercent;
  final double amplitude;
  final String statusMessage;
  final String? errorMessage;

  bool get isReady => modelStatus == SttModelStatus.ready;
  bool get isRecording => listeningState == SttListeningState.recording;
  bool get isTranscribing => listeningState == SttListeningState.transcribing;
}

/// Pluggable offline Speech-to-Text contract.
///
/// English runs via `sherpa_onnx` Whisper Tiny ONNX in v1; future Sunbird AI
/// Luganda/Acholi/Runyankore ONNX models plug cleanly into this same interface.
abstract class SpeechToTextService {
  ValueListenable<SttState> get state;
  Future<void> initialize();
  Future<void> downloadEnglishModel();
  Future<void> uninstallModel();
  Future<bool> startListening();
  Future<String?> stopAndTranscribe();
  Future<void> cancelRecording();
  Future<void> dispose();
}

/// 100% offline English STT powered by `sherpa_onnx` (Whisper tiny.en int8 ONNX,
/// ~113 MB total) + `record` 16 kHz mono PCM WAV capture.
class SherpaOnnxSttService implements SpeechToTextService {
  SherpaOnnxSttService({http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  static const _encoderFile = 'tiny.en-encoder.int8.onnx';
  static const _decoderFile = 'tiny.en-decoder.int8.onnx';
  static const _tokensFile = 'tiny.en-tokens.txt';

  static const _baseHfUrl =
      'https://huggingface.co/csukuangfj/sherpa-onnx-whisper-tiny.en/resolve/main';

  final http.Client _httpClient;
  final AudioRecorder _recorder = AudioRecorder();

  final ValueNotifier<SttState> _state = ValueNotifier(
    const SttState(
      modelStatus: SttModelStatus.notInstalled,
      listeningState: SttListeningState.idle,
      statusMessage:
          'Download once on Wi-Fi (~113 MB) so you can speak your questions instead of typing.',
    ),
  );
  @override
  ValueListenable<SttState> get state => _state;

  sherpa.OfflineRecognizer? _recognizer;
  StreamSubscription<Amplitude>? _ampSub;
  String? _activeRecordingPath;

  Future<Directory> _modelDir() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory(p.join(base.path, 'stt_whisper_tiny_en'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  @override
  Future<void> initialize() async {
    final dir = await _modelDir();
    final encoder = File(p.join(dir.path, _encoderFile));
    final decoder = File(p.join(dir.path, _decoderFile));
    final tokens = File(p.join(dir.path, _tokensFile));

    if (await encoder.exists() &&
        await decoder.exists() &&
        await tokens.exists()) {
      try {
        sherpa.initBindings();
        _recognizer?.free();
        _recognizer = sherpa.OfflineRecognizer(
          sherpa.OfflineRecognizerConfig(
            model: sherpa.OfflineModelConfig(
              whisper: sherpa.OfflineWhisperModelConfig(
                encoder: encoder.path,
                decoder: decoder.path,
                language: 'en',
                task: 'transcribe',
              ),
              tokens: tokens.path,
              numThreads: 2,
              provider: 'cpu',
            ),
          ),
        );
        _state.value = const SttState(
          modelStatus: SttModelStatus.ready,
          listeningState: SttListeningState.idle,
          statusMessage: 'Voice typing is saved on your phone and works offline.',
        );
      } catch (e) {
        _state.value = SttState(
          modelStatus: SttModelStatus.error,
          listeningState: SttListeningState.idle,
          statusMessage: 'Could not start voice typing right now.',
          errorMessage: e.toString(),
        );
      }
    } else {
      _state.value = const SttState(
        modelStatus: SttModelStatus.notInstalled,
        listeningState: SttListeningState.idle,
        statusMessage:
            'Download voice typing once on Wi-Fi (~113 MB) to speak instead of typing.',
      );
    }
  }

  @override
  Future<void> downloadEnglishModel() async {
    final dir = await _modelDir();
    const files = [_tokensFile, _encoderFile, _decoderFile];

    _state.value = const SttState(
      modelStatus: SttModelStatus.downloading,
      listeningState: SttListeningState.idle,
      downloadPercent: 1,
      statusMessage: 'Downloading offline English voice model...',
    );

    try {
      for (var idx = 0; idx < files.length; idx++) {
        final name = files[idx];
        final dest = File(p.join(dir.path, name));
        final uri = Uri.parse('$_baseHfUrl/$name');
        final request = http.Request('GET', uri);
        final response = await _httpClient.send(request);
        if (response.statusCode != 200) {
          throw HttpException('HTTP ${response.statusCode} downloading $name');
        }
        final total = response.contentLength ?? 0;
        var received = 0;
        final sink = dest.openWrite();
        await for (final chunk in response.stream) {
          sink.add(chunk);
          received += chunk.length;
          final fileFraction = total > 0 ? received / total : 0.5;
          final overall = (((idx + fileFraction) / files.length) * 100)
              .round()
              .clamp(1, 99);
          _state.value = SttState(
            modelStatus: SttModelStatus.downloading,
            listeningState: SttListeningState.idle,
            downloadPercent: overall,
            statusMessage: 'Downloading offline speech ($overall%)...',
          );
        }
        await sink.close();
      }
      await initialize();
    } catch (e) {
      _state.value = SttState(
        modelStatus: SttModelStatus.error,
        listeningState: SttListeningState.idle,
        statusMessage: 'Offline voice download failed.',
        errorMessage: e.toString(),
      );
    }
  }

  @override
  Future<void> uninstallModel() async {
    await cancelRecording();
    _recognizer?.free();
    _recognizer = null;
    final dir = await _modelDir();
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
    await initialize();
  }

  @override
  Future<bool> startListening() async {
    if (!_state.value.isReady || _recognizer == null) {
      return false;
    }

    final micPerm = await Permission.microphone.request();
    if (!micPerm.isGranted) {
      _state.value = SttState(
        modelStatus: _state.value.modelStatus,
        listeningState: SttListeningState.idle,
        statusMessage: _state.value.statusMessage,
        errorMessage: 'Microphone permission is needed to listen to your question.',
      );
      return false;
    }

    final tmpDir = await getTemporaryDirectory();
    _activeRecordingPath = p.join(
      tmpDir.path,
      'ukweli_voice_${DateTime.now().millisecondsSinceEpoch}.wav',
    );

    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
      ),
      path: _activeRecordingPath!,
    );

    _ampSub?.cancel();
    _ampSub = _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 90))
        .listen((amp) {
      final normalized = ((amp.current + 50.0) / 50.0).clamp(0.0, 1.0);
      _state.value = SttState(
        modelStatus: _state.value.modelStatus,
        listeningState: SttListeningState.recording,
        amplitude: normalized,
        statusMessage: 'Listening... tap again when you finish speaking.',
      );
    });

    _state.value = SttState(
      modelStatus: _state.value.modelStatus,
      listeningState: SttListeningState.recording,
      statusMessage: 'Listening... tap again when you finish speaking.',
    );
    return true;
  }

  @override
  Future<String?> stopAndTranscribe() async {
    await _ampSub?.cancel();
    _ampSub = null;

    final recordedPath = await _recorder.stop() ?? _activeRecordingPath;
    _activeRecordingPath = null;

    if (recordedPath == null || _recognizer == null) {
      _state.value = SttState(
        modelStatus: _state.value.modelStatus,
        listeningState: SttListeningState.idle,
        statusMessage: _state.value.statusMessage,
      );
      return null;
    }

    _state.value = SttState(
      modelStatus: _state.value.modelStatus,
      listeningState: SttListeningState.transcribing,
      statusMessage: 'Understanding your voice offline...',
    );

    try {
      final wave = sherpa.readWave(recordedPath);
      final stream = _recognizer!.createStream();
      stream.acceptWaveform(samples: wave.samples, sampleRate: wave.sampleRate);
      _recognizer!.decode(stream);
      final result = _recognizer!.getResult(stream);
      stream.free();

      final transcript = result.text.trim();
      _state.value = SttState(
        modelStatus: _state.value.modelStatus,
        listeningState: SttListeningState.idle,
        statusMessage: 'Voice typing is saved on your phone and works offline.',
      );
      return transcript.isEmpty ? null : transcript;
    } catch (e) {
      _state.value = SttState(
        modelStatus: _state.value.modelStatus,
        listeningState: SttListeningState.idle,
        statusMessage: 'Voice typing is saved on your phone and works offline.',
        errorMessage: 'Could not hear clearly. Please try speaking again.',
      );
      return null;
    } finally {
      // Ephemeral privacy: immediately wipe temporary voice recording from disk.
      final f = File(recordedPath);
      if (await f.exists()) {
        await f.delete();
      }
    }
  }

  @override
  Future<void> cancelRecording() async {
    await _ampSub?.cancel();
    _ampSub = null;
    if (await _recorder.isRecording()) {
      await _recorder.cancel();
    }
    if (_activeRecordingPath != null) {
      final f = File(_activeRecordingPath!);
      if (await f.exists()) {
        await f.delete();
      }
      _activeRecordingPath = null;
    }
    _state.value = SttState(
      modelStatus: _state.value.modelStatus,
      listeningState: SttListeningState.idle,
      statusMessage: _state.value.statusMessage,
    );
  }

  @override
  Future<void> dispose() async {
    await cancelRecording();
    await _recorder.dispose();
    _recognizer?.free();
    _recognizer = null;
    _state.dispose();
  }
}
