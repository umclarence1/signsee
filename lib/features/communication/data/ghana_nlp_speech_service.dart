import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../domain/speech_service.dart';

class GhanaNlpSpeechService implements SpeechService {
  GhanaNlpSpeechService({
    http.Client? client,
    AudioRecorder? recorder,
    AudioPlayer? player,
    FlutterTts? deviceTts,
  }) : _client = client ?? http.Client(),
       _recorder = recorder ?? AudioRecorder(),
       _player = player ?? AudioPlayer(),
       _deviceTts = deviceTts ?? FlutterTts();

  static const _apiKey = String.fromEnvironment('GHANA_NLP_API_KEY');
  static const _asrEndpoint =
      'https://translation-api.ghananlp.org/asr/v1/transcribe';
  static const _ttsEndpoint =
      'https://translation-api.ghananlp.org/tts/v1/synthesize';
  static const _translationEndpoint =
      'https://translation-api.ghananlp.org/v1/translate';

  final http.Client _client;
  final AudioRecorder _recorder;
  final AudioPlayer _player;
  final FlutterTts _deviceTts;
  String? _recordingPath;

  @override
  bool get isConfigured => _apiKey.isNotEmpty;

  void _requireConfiguration() {
    if (!isConfigured) {
      throw const SpeechServiceException(
        'Speech service is not configured for this build.',
      );
    }
  }

  @override
  Future<void> startListening() async {
    _requireConfiguration();
    if (!await _recorder.hasPermission()) {
      throw const SpeechServiceException(
        'Microphone permission is required to listen.',
      );
    }
    final directory = await getTemporaryDirectory();
    _recordingPath =
        '${directory.path}/claritybridge_${DateTime.now().millisecondsSinceEpoch}.wav';
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
        bitRate: 128000,
      ),
      path: _recordingPath!,
    );
  }

  @override
  Future<String> stopAndTranscribe({required String language}) async {
    _requireConfiguration();
    final recordedPath = await _recorder.stop() ?? _recordingPath;
    if (recordedPath == null) {
      throw const SpeechServiceException('No recording was created.');
    }

    final file = File(recordedPath);
    try {
      if (!await file.exists() || await file.length() == 0) {
        throw const SpeechServiceException('The recording was empty.');
      }
      final response = await _client
          .post(
            Uri.parse('$_asrEndpoint?language=$language'),
            headers: {
              'Content-Type': 'audio/wav',
              'Ocp-Apim-Subscription-Key': _apiKey,
            },
            body: await file.readAsBytes(),
          )
          .timeout(const Duration(seconds: 45));
      if (response.statusCode != 200) {
        throw SpeechServiceException(
          'Transcription failed (${response.statusCode}). Please try again.',
        );
      }
      final decoded = jsonDecode(response.body);
      final text = decoded is String
          ? decoded
          : (decoded as Map<String, dynamic>)['transcription']?.toString() ??
                '';
      if (text.trim().isEmpty) {
        throw const SpeechServiceException('No speech was recognized.');
      }
      return text.trim();
    } finally {
      if (await file.exists()) await file.delete();
      _recordingPath = null;
    }
  }

  @override
  Future<String> translateAndSpeak({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    try {
      return await _translateAndSpeak(
        text: text,
        sourceLanguage: sourceLanguage,
        targetLanguage: targetLanguage,
      );
    } on SpeechServiceException {
      rethrow;
    } on TimeoutException {
      throw const SpeechServiceException(
        'The speech service timed out. Please try again.',
      );
    } on SocketException {
      throw const SpeechServiceException(
        'No internet connection. Reconnect and try again.',
      );
    } on http.ClientException {
      throw const SpeechServiceException(
        'The speech service could not be reached from this device.',
      );
    } catch (error) {
      throw SpeechServiceException(
        'Speech failed on this device (${error.runtimeType}).',
      );
    }
  }

  Future<String> _translateAndSpeak({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    if (text.trim().isEmpty) return '';
    // Plain English speech uses the device voice and needs no API key.
    if (sourceLanguage != 'eng' || targetLanguage != 'eng') {
      _requireConfiguration();
    }
    final translatedText = await _translate(
      text: text.trim(),
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
    );
    if (targetLanguage == 'eng') {
      await _speakEnglish(translatedText);
      return translatedText;
    }
    final response = await _client
        .post(
          Uri.parse(_ttsEndpoint),
          headers: {
            'Content-Type': 'application/json',
            'Ocp-Apim-Subscription-Key': _apiKey,
          },
          body: jsonEncode({
            'text': translatedText,
            'language': _ttsLanguageCode(targetLanguage),
            'speaker_id': 'female',
          }),
        )
        .timeout(const Duration(seconds: 45));
    if (response.statusCode != 200) {
      throw SpeechServiceException(
        'Speech generation failed (${response.statusCode}). Please try again.',
      );
    }

    await _player.stop();
    await _player.setReleaseMode(ReleaseMode.stop);
    await _player.setVolume(0.85);
    await _player.play(BytesSource(response.bodyBytes));
    return translatedText;
  }

  Future<void> _speakEnglish(String text) async {
    await _player.stop();
    await _deviceTts.stop();
    await _deviceTts.setLanguage('en-US');
    await _deviceTts.setSpeechRate(0.48);
    await _deviceTts.setPitch(1);
    await _deviceTts.setVolume(0.9);
    await _deviceTts.awaitSpeakCompletion(true);
    final result = await _deviceTts.speak(text);
    if (result != 1) {
      throw const SpeechServiceException(
        'English speech could not start on this device.',
      );
    }
  }

  Future<String> _translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    if (sourceLanguage == targetLanguage) return text;
    final response = await _client
        .post(
          Uri.parse(_translationEndpoint),
          headers: {
            'Content-Type': 'application/json',
            'Ocp-Apim-Subscription-Key': _apiKey,
          },
          body: jsonEncode({
            'text': text,
            'source_language': sourceLanguage,
            'target_language': targetLanguage,
          }),
        )
        .timeout(const Duration(seconds: 45));
    if (response.statusCode != 200) {
      throw SpeechServiceException(
        'Translation failed (${response.statusCode}). Please try again.',
      );
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final translated = decoded['text']?.toString().trim() ?? '';
    if (translated.isEmpty) {
      throw const SpeechServiceException('The translation was empty.');
    }
    return translated;
  }

  String _ttsLanguageCode(String language) => switch (language) {
    'twi' => 'tw',
    'ewe' => 'ee',
    _ => language,
  };

  @override
  Future<void> dispose() async {
    await _recorder.dispose();
    await _player.dispose();
    await _deviceTts.stop();
    _client.close();
  }
}
