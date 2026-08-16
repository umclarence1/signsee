abstract interface class SpeechService {
  bool get isConfigured;

  Future<void> startListening();
  Future<String> stopAndTranscribe({required String language});
  Future<String> translateAndSpeak({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  });
  Future<void> dispose();
}

class SpeechServiceException implements Exception {
  const SpeechServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}
