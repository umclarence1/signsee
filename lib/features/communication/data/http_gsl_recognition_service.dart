import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/sign_recognition.dart';

class HttpGslRecognitionService implements GslRecognitionService {
  HttpGslRecognitionService({http.Client? client})
    : _client = client ?? http.Client();

  static const _endpoint = String.fromEnvironment('GSL_RECOGNITION_URL');
  static const _apiKey = String.fromEnvironment('GSL_API_KEY');

  final http.Client _client;

  @override
  bool get isConfigured => _endpoint.isNotEmpty;

  @override
  Future<SignRecognition> recognizeVideo(String videoPath) async {
    if (!isConfigured) {
      throw const GslRecognitionException(
        'GSL recognition is awaiting its service URL.',
      );
    }

    final request = http.MultipartRequest('POST', Uri.parse(_endpoint));
    if (_apiKey.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $_apiKey';
    }
    request.files.add(await http.MultipartFile.fromPath('video', videoPath));

    final streamed = await _client
        .send(request)
        .timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GslRecognitionException(
        'GSL recognition failed (${response.statusCode}). Please try again.',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final text = (decoded['text'] ?? decoded['label'] ?? decoded['gloss'])
        ?.toString()
        .trim();
    final confidenceValue = decoded['confidence'];
    final confidence = confidenceValue is num
        ? confidenceValue.toDouble().clamp(0.0, 1.0).toDouble()
        : 0.0;
    if (text == null || text.isEmpty) {
      throw const GslRecognitionException(
        'The GSL service returned no recognized sign.',
      );
    }

    final gloss = decoded['gloss']?.toString();
    if (gloss == 'UNKNOWN' || confidence <= 0) {
      throw GslRecognitionException(
        text.toLowerCase().contains('no hands')
            ? 'No hands were detected. Keep both hands and your upper body in view.'
            : 'That sign was not recognized. Please try again.',
      );
    }

    return SignRecognition(
      text: text,
      gloss: decoded['gloss']?.toString(),
      confidence: confidence,
    );
  }

  @override
  void close() => _client.close();
}
