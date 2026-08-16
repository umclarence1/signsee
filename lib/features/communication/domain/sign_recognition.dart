class SignRecognition {
  const SignRecognition({
    required this.text,
    required this.confidence,
    this.gloss,
  });

  final String text;
  final double confidence;
  final String? gloss;
}

abstract interface class GslRecognitionService {
  bool get isConfigured;

  Future<SignRecognition> recognizeVideo(String videoPath);

  void close();
}

class GslRecognitionException implements Exception {
  const GslRecognitionException(this.message);

  final String message;

  @override
  String toString() => message;
}
