import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../domain/models/chat_session.dart';
import '../../domain/models/grounded_answer.dart';

/// Private on-device SQLite storage for Ukweli chat history.
///
/// Never syncs to any cloud server. Users can delete any single chat or wipe
/// all chat history in one tap.
class LocalChatDatabase {
  LocalChatDatabase({this.databasePathOverride});

  static const String _dbName = 'ukweli_chats.db';
  static const int _dbVersion = 1;

  final String? databasePathOverride;
  Database? _db;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    final dbPath =
        databasePathOverride ?? p.join(await getDatabasesPath(), _dbName);
    _db = await openDatabase(
      dbPath,
      version: _dbVersion,
      singleInstance: databasePathOverride == null,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE chat_sessions (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            last_preview TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE chat_turns (
            id TEXT PRIMARY KEY,
            session_id TEXT NOT NULL,
            turn_index INTEGER NOT NULL,
            payload_json TEXT NOT NULL,
            created_at TEXT NOT NULL,
            FOREIGN KEY (session_id) REFERENCES chat_sessions(id) ON DELETE CASCADE
          )
        ''');

        await db.execute(
          'CREATE INDEX idx_chat_turns_session ON chat_turns(session_id, turn_index)',
        );
      },
    );
    return _db!;
  }

  Future<List<ChatSession>> listSessions() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT s.id, s.title, s.created_at, s.updated_at, s.last_preview,
             COUNT(t.id) AS turn_count
      FROM chat_sessions s
      LEFT JOIN chat_turns t ON t.session_id = s.id
      GROUP BY s.id
      ORDER BY s.updated_at DESC
    ''');

    return rows.map((row) {
      return ChatSession(
        id: row['id'] as String,
        title: row['title'] as String,
        createdAt:
            DateTime.tryParse(row['created_at'] as String? ?? '') ??
            DateTime.now(),
        updatedAt:
            DateTime.tryParse(row['updated_at'] as String? ?? '') ??
            DateTime.now(),
        turnCount: (row['turn_count'] as int?) ?? 0,
        lastPreview: row['last_preview'] as String? ?? '',
      );
    }).toList(growable: false);
  }

  Future<List<GroundedAnswer>> getTurns(String sessionId) async {
    final db = await database;
    final rows = await db.query(
      'chat_turns',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'turn_index ASC',
    );
    return rows.map((row) {
      final decoded =
          jsonDecode(row['payload_json'] as String) as Map<String, dynamic>;
      return GroundedAnswer.fromJson(decoded);
    }).toList(growable: false);
  }

  Future<void> upsertSessionWithTurn({
    required ChatSession session,
    required int turnIndex,
    required GroundedAnswer turn,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      // Use true UPSERT (ON CONFLICT DO UPDATE) instead of INSERT OR REPLACE
      // so updating a session never fires ON DELETE CASCADE on chat_turns.
      await txn.rawInsert(
        '''
        INSERT INTO chat_sessions (id, title, created_at, updated_at, last_preview)
        VALUES (?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
          updated_at = excluded.updated_at,
          last_preview = excluded.last_preview
        ''',
        [
          session.id,
          session.title,
          session.createdAt.toIso8601String(),
          session.updatedAt.toIso8601String(),
          session.lastPreview,
        ],
      );

      await txn.insert(
        'chat_turns',
        {
          'id': turn.id,
          'session_id': session.id,
          'turn_index': turnIndex,
          'payload_json': jsonEncode(turn.toJson()),
          'created_at': turn.createdAt.toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> deleteSession(String sessionId) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        'chat_turns',
        where: 'session_id = ?',
        whereArgs: [sessionId],
      );
      await txn.delete(
        'chat_sessions',
        where: 'id = ?',
        whereArgs: [sessionId],
      );
    });
  }

  Future<void> deleteAllSessions() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('chat_turns');
      await txn.delete('chat_sessions');
    });
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
