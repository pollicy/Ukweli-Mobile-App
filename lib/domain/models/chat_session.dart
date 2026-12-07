/// Metadata for a saved local chat conversation on the user's phone.
class ChatSession {
  const ChatSession({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.turnCount,
    required this.lastPreview,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int turnCount;
  final String lastPreview;
}

/// Compact representation of a prior turn used as continual memory for
/// follow-up questions in the same chat.
class ConversationMemoryTurn {
  const ConversationMemoryTurn({
    required this.question,
    required this.replySummary,
  });

  final String question;
  final String replySummary;
}
