import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../domain/models/kb_sync_models.dart';
import '../../domain/models/knowledge_chunk.dart';
import '../../domain/models/lexicon_entry.dart';
import '../../domain/models/referral_service.dart';

/// Local SQLite + FTS5 knowledge store for Ukweli's offline RAG pipeline.
///
/// Stores ONLY community knowledge (law, customary practice, consented
/// anonymised stories, multilingual lexicon, and public referral services).
/// Never stores user conversations or personal data.
class LocalKbDatabase {
  LocalKbDatabase({this.databasePathOverride, this.seedJsonOverride});

  static const String _dbName = 'ukweli_knowledge.db';
  static const int _dbVersion = 1;
  static const String _seedAssetPath = 'assets/kb/ukweli_seed_kb.json';

  final String? databasePathOverride;
  final String? seedJsonOverride;

  Database? _db;
  Future<Database>? _opening;
  bool _fts5Available = false;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    final inFlight = _opening ??= _open();
    try {
      _db = await inFlight;
      return _db!;
    } finally {
      if (identical(_opening, inFlight)) {
        _opening = null;
      }
    }
  }

  Future<Database> _open() async {
    final dbPath =
        databasePathOverride ?? p.join(await getDatabasesPath(), _dbName);
    final db = await openDatabase(
      dbPath,
      version: _dbVersion,
      onCreate: (db, version) async {
        await _createSchema(db);
      },
    );

    // Always verify whether the FTS5 virtual table actually exists on disk
    // (Android's system SQLite often omits FTS5, so onCreate catches it and
    // skips creating chunks_fts; subsequent opens must not assume it exists).
    final ftsRows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'chunks_fts'",
    );
    _fts5Available = ftsRows.isNotEmpty;

    final metaRows = await db.query(
      'kb_meta',
      where: "key IN ('pack_version', 'seed_sha256')",
    );
    final meta = {
      for (final row in metaRows) row['key'] as String: row['value'] as String,
    };
    final installedVersion = int.tryParse(meta['pack_version'] ?? '') ?? 0;
    final rawSeed =
        seedJsonOverride ?? await rootBundle.loadString(_seedAssetPath);
    final seedDigest = sha256.convert(utf8.encode(rawSeed)).toString();
    final needsSeed = meta['pack_version'] == null ||
        (installedVersion <= 1 && meta['seed_sha256'] != seedDigest);

    if (needsSeed) {
      final pack = KnowledgePack.fromJson(
        jsonDecode(rawSeed) as Map<String, dynamic>,
      );
      if (installedVersion <= pack.packVersion) {
        await applyKnowledgePack(pack, dbOverride: db);
        await db.insert(
          'kb_meta',
          {'key': 'seed_sha256', 'value': seedDigest},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    }
    return db;
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE kb_meta (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE knowledge_chunks (
        id TEXT PRIMARY KEY,
        pillar TEXT NOT NULL,
        language TEXT NOT NULL,
        title TEXT NOT NULL,
        plain_summary TEXT NOT NULL,
        body TEXT NOT NULL,
        topic_tags TEXT NOT NULL,
        region TEXT NOT NULL,
        source_attribution TEXT NOT NULL,
        consent_status TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE lexicon_entries (
        id TEXT PRIMARY KEY,
        term TEXT NOT NULL,
        local_terms_json TEXT NOT NULL,
        english_concept TEXT NOT NULL,
        lived_meaning TEXT NOT NULL,
        synonyms TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE referral_services (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        district TEXT NOT NULL,
        region TEXT NOT NULL,
        phone TEXT NOT NULL,
        sms_number TEXT NOT NULL,
        address TEXT NOT NULL,
        hours TEXT NOT NULL,
        languages TEXT NOT NULL,
        is_free INTEGER NOT NULL,
        notes TEXT NOT NULL,
        verified_at TEXT NOT NULL
      )
    ''');

    try {
      await db.execute('''
        CREATE VIRTUAL TABLE chunks_fts USING fts5(
          chunk_id UNINDEXED,
          title,
          plain_summary,
          body,
          topic_tags,
          tokenize = 'porter unicode61'
        )
      ''');
      _fts5Available = true;
    } catch (_) {
      _fts5Available = false;
    }
  }

  /// Atomically applies an initial or updated [KnowledgePack] (from GitHub)
  /// including tombstone deletions (`deleted: true`) for withdrawn stories.
  Future<void> applyKnowledgePack(
    KnowledgePack pack, {
    Database? dbOverride,
  }) async {
    final db = dbOverride ?? await database;
    await db.transaction((txn) async {
      for (final chunk in pack.chunks) {
        if (chunk.deleted) {
          await txn.delete(
            'knowledge_chunks',
            where: 'id = ?',
            whereArgs: [chunk.id],
          );
          if (_fts5Available) {
            await txn.delete(
              'chunks_fts',
              where: 'chunk_id = ?',
              whereArgs: [chunk.id],
            );
          }
        } else {
          await txn.insert(
            'knowledge_chunks',
            chunk.toDbMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          if (_fts5Available) {
            await txn.delete(
              'chunks_fts',
              where: 'chunk_id = ?',
              whereArgs: [chunk.id],
            );
            await txn.insert('chunks_fts', {
              'chunk_id': chunk.id,
              'title': chunk.title,
              'plain_summary': chunk.plainSummary,
              'body': chunk.body,
              'topic_tags': chunk.topicTags.join(' '),
            });
          }
        }
      }

      for (final entry in pack.lexicon) {
        if (entry.deleted) {
          await txn.delete(
            'lexicon_entries',
            where: 'id = ?',
            whereArgs: [entry.id],
          );
        } else {
          await txn.insert(
            'lexicon_entries',
            {
              'id': entry.id,
              'term': entry.term,
              'local_terms_json': jsonEncode(entry.localTerms),
              'english_concept': entry.englishConcept,
              'lived_meaning': entry.livedMeaning,
              'synonyms': entry.synonyms.join(', '),
              'updated_at': entry.updatedAt,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }

      for (final service in pack.referrals) {
        if (service.deleted) {
          await txn.delete(
            'referral_services',
            where: 'id = ?',
            whereArgs: [service.id],
          );
        } else {
          await txn.insert(
            'referral_services',
            {
              'id': service.id,
              'name': service.name,
              'category': service.category.storageKey,
              'district': service.district,
              'region': service.region,
              'phone': service.phone,
              'sms_number': service.smsNumber,
              'address': service.address,
              'hours': service.hours,
              'languages': service.languages.join(', '),
              'is_free': service.isFree ? 1 : 0,
              'notes': service.notes,
              'verified_at': service.verifiedAt,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }

      await txn.insert(
        'kb_meta',
        {'key': 'pack_version', 'value': pack.packVersion.toString()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert(
        'kb_meta',
        {'key': 'published_at', 'value': pack.publishedAt},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert(
        'kb_meta',
        {'key': 'publisher', 'value': pack.publisher},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<KbStats> getStats() async {
    final db = await database;
    final metaRows = await db.query('kb_meta');
    final meta = {
      for (final r in metaRows) r['key'] as String: r['value'] as String,
    };

    Future<int> countWhere(String table, [String? where, List<Object?>? args]) async {
      final rows = await db.rawQuery(
        'SELECT COUNT(*) AS c FROM $table${where == null ? '' : ' WHERE $where'}',
        args,
      );
      return (rows.first['c'] as int?) ?? 0;
    }

    return KbStats(
      packVersion: int.tryParse(meta['pack_version'] ?? '1') ?? 1,
      publishedAt: meta['published_at'] ?? '',
      lawCount: await countWhere(
        'knowledge_chunks',
        'pillar = ?',
        [KnowledgePillar.statutoryLaw.storageKey],
      ),
      customaryCount: await countWhere(
        'knowledge_chunks',
        'pillar = ?',
        [KnowledgePillar.customaryPractice.storageKey],
      ),
      storyCount: await countWhere(
        'knowledge_chunks',
        'pillar = ?',
        [KnowledgePillar.womensStory.storageKey],
      ),
      lexiconCount: await countWhere('lexicon_entries'),
      referralCount: await countWhere('referral_services'),
    );
  }

  Future<List<KnowledgeChunk>> getAllChunks({KnowledgePillar? pillar}) async {
    final db = await database;
    final rows = await db.query(
      'knowledge_chunks',
      where: pillar == null ? null : 'pillar = ?',
      whereArgs: pillar == null ? null : [pillar.storageKey],
      orderBy: 'pillar ASC, title ASC',
    );
    return rows.map(_chunkFromRow).toList(growable: false);
  }

  /// Tracks whether the most recent FTS5 query succeeded (used in tests and
  /// diagnostics to verify SQLite FTS5 BM25 ranking is active).
  bool _lastSearchUsedFts5 = false;
  bool get lastSearchUsedFts5 => _lastSearchUsedFts5;

  Future<List<KnowledgeChunk>> searchChunksFts(
    List<String> terms, {
    int limit = 18,
  }) async {
    _lastSearchUsedFts5 = false;
    final db = await database;
    final sanitized = terms
        .map((t) => t.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), ''))
        .where((t) => t.length >= 2)
        .toSet()
        .toList(growable: false);
    if (sanitized.isEmpty) {
      return getAllChunks();
    }

    if (_fts5Available) {
      try {
        final matchExpr = sanitized.map((t) => '"$t"*').join(' OR ');
        // chunks_fts has 5 columns: chunk_id (UNINDEXED), title, plain_summary,
        // body, topic_tags — bm25() requires one weight per column.
        final rows = await db.rawQuery(
          '''
          SELECT c.*
          FROM chunks_fts f
          JOIN knowledge_chunks c ON c.id = f.chunk_id
          WHERE chunks_fts MATCH ?
          ORDER BY bm25(chunks_fts, 0.0, 4.0, 2.5, 1.0, 3.0)
          LIMIT ?
          ''',
          [matchExpr, limit],
        );
        _lastSearchUsedFts5 = true;
        if (rows.isNotEmpty) {
          return rows.map(_chunkFromRow).toList(growable: false);
        }
      } catch (_) {
        // Fall back to lexical scoring below if FTS5 rejects expression.
      }
    }

    final all = await getAllChunks();
    return all;
  }

  Future<List<LexiconEntry>> getAllLexicon() async {
    final db = await database;
    final rows = await db.query('lexicon_entries', orderBy: 'term ASC');
    return rows.map(_lexiconFromRow).toList(growable: false);
  }

  Future<List<ReferralService>> getAllReferrals({
    ReferralCategory? category,
    String? searchQuery,
  }) async {
    final db = await database;
    final rows = await db.query(
      'referral_services',
      where: category == null ? null : 'category = ?',
      whereArgs: category == null ? null : [category.storageKey],
      orderBy: 'is_free DESC, name ASC',
    );
    final all = rows.map(_referralFromRow).toList(growable: false);
    final q = searchQuery?.trim().toLowerCase() ?? '';
    if (q.isEmpty) return all;
    return all.where((r) {
      final hay =
          '${r.name} ${r.district} ${r.region} ${r.category.label} ${r.notes} ${r.languages.join(' ')}'
              .toLowerCase();
      return hay.contains(q);
    }).toList(growable: false);
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
    _opening = null;
  }

  KnowledgeChunk _chunkFromRow(Map<String, Object?> row) {
    return KnowledgeChunk.fromJson({
      'id': row['id'],
      'pillar': row['pillar'],
      'language': row['language'],
      'title': row['title'],
      'plain_summary': row['plain_summary'],
      'body': row['body'],
      'topic_tags': row['topic_tags'],
      'region': row['region'],
      'source_attribution': row['source_attribution'],
      'consent_status': row['consent_status'],
      'updated_at': row['updated_at'],
    });
  }

  LexiconEntry _lexiconFromRow(Map<String, Object?> row) {
    return LexiconEntry.fromJson({
      'id': row['id'],
      'term': row['term'],
      'local_terms': jsonDecode((row['local_terms_json'] as String?) ?? '{}'),
      'english_concept': row['english_concept'],
      'lived_meaning': row['lived_meaning'],
      'synonyms': row['synonyms'],
      'updated_at': row['updated_at'],
    });
  }

  ReferralService _referralFromRow(Map<String, Object?> row) {
    return ReferralService.fromJson({
      'id': row['id'],
      'name': row['name'],
      'category': row['category'],
      'district': row['district'],
      'region': row['region'],
      'phone': row['phone'],
      'sms_number': row['sms_number'],
      'address': row['address'],
      'hours': row['hours'],
      'languages': row['languages'],
      'is_free': row['is_free'],
      'notes': row['notes'],
      'verified_at': row['verified_at'],
    });
  }
}
