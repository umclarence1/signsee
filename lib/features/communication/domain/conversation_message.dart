enum ConversationSpeaker { me, other }

class ConversationMessage {
  const ConversationMessage({
    required this.text,
    required this.speaker,
    required this.createdAt,
  });

  final String text;
  final ConversationSpeaker speaker;
  final DateTime createdAt;
}
