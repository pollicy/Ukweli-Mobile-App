import '../../domain/models/chat_session.dart';
import '../../domain/models/grounded_answer.dart';
import '../services/local_chat_database.dart';

/// Repository managing private on-device chat history, deletion, and
/// continual multi-turn conversation memory.
class ChatHistoryRepository {
  ChatHistoryRepository({required this._database});

  final LocalChatDatabase _database;

  Future<List<ChatSession>> listSessions() => _database.listSessions();

  Future<List<GroundedAnswer>> getTurns(String sessionId) =>
      _database.getTurns(sessionId);

  /// Saves [turn] into [existingSession] (or creates a new session titled from
  /// the first question) and returns the updated [ChatSession].
  Future<ChatSession> saveTurn({
    required ChatSession? existingSession,
    required int turnIndex,
    required GroundedAnswer turn,
  }) async {
    final now = DateTime.now();
    final preview = turn.toMemorySummary();

    final session = existingSession == null
        ? ChatSession(
            id: 'chat_${now.microsecondsSinceEpoch}',
            title: _makeChatTitle(turn.question),
            createdAt: now,
            updatedAt: now,
            turnCount: 1,
            lastPreview: preview,
          )
        : ChatSession(
            id: existingSession.id,
            title: existingSession.title,
            createdAt: existingSession.createdAt,
            updatedAt: now,
            turnCount: turnIndex + 1,
            lastPreview: preview,
          );

    await _database.upsertSessionWithTurn(
      session: session,
      turnIndex: turnIndex,
      turn: turn,
    );
    return session;
  }

  Future<void> deleteSession(String sessionId) =>
      _database.deleteSession(sessionId);

  Future<void> deleteAllSessions() => _database.deleteAllSessions();

  /// Builds the full conversation memory for the active chat so both RAG topic
  /// anchoring and on-device Gemma can reference the entire conversation
  /// (older turns are hierarchically compressed inside [GemmaLlmService]).
  List<ConversationMemoryTurn> buildMemory(
    List<GroundedAnswer> turns, {
    int? maxTurns,
  }) {
    if (turns.isEmpty) return const [];
    final slice = (maxTurns == null || turns.length <= maxTurns)
        ? turns
        : turns.sublist(turns.length - maxTurns);
    return slice
        .map(
          (t) => ConversationMemoryTurn(
            question: t.question,
            replySummary: t.toMemorySummary(),
          ),
        )
        .toList(growable: false);
  }

  String _makeChatTitle(String rawQuestion) {
    final clean = rawQuestion.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.length <= 44) return clean;
    return '${clean.substring(0, 43).trimRight()}…';
  }
}
