import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_sqlcipher/sqflite.dart';

import 'database_encryption.dart';

/// The app's encrypted SQLite database (SQLCipher).
///
/// The file is always encrypted on disk. While the app is in the background
/// the database is also closed, so the unlocked connection and its key are
/// not kept in memory while the app is inactive (requirement #3). It opens
/// again, with the key from the Android Keystore, the next time it is used.
class QuizDatabase {
  static Future<Database>? _opening;
  static AppLifecycleListener? _lifecycle;
  static Timer? _closeTimer;

  /// How long the app must stay in the background before the database
  /// closes. The delay lets a save that is still running finish first.
  static const closeDelay = Duration(seconds: 5);

  /// Closes the database whenever the app stays in the background for
  /// [closeDelay]. Call it once when the app starts.
  static void closeWhenInactive() {
    _lifecycle ??= AppLifecycleListener(
      onPause: _scheduleClose,
      onDetach: _scheduleClose,
      onResume: () => _closeTimer?.cancel(),
    );
  }

  /// Whether the database is waiting to close in the background.
  @visibleForTesting
  static bool get closeScheduled => _closeTimer?.isActive ?? false;

  static void _scheduleClose() {
    _closeTimer?.cancel();
    _closeTimer = Timer(closeDelay, () => unawaited(close()));
  }

  /// Closes the database if it is open. The next [open] unlocks it again.
  static Future<void> close() async {
    final opening = _opening;
    if (opening == null) return;
    _opening = null;
    try {
      await (await opening).close();
    } catch (error) {
      debugPrint('Could not close the database: $error');
    }
  }

  static Future<Database> open() async {
    final opening = _opening ??= _open();
    try {
      return await opening;
    } catch (_) {
      if (identical(_opening, opening)) _opening = null;
      rethrow;
    }
  }

  static Future<Database> _open() async {
    final filename = path.join(await getDatabasesPath(), 'quizlet.db');
    final password = await DatabaseEncryption.prepare(filename);
    return openDatabase(
      filename,
      password: password,
      version: 8,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
        await db.execute('PRAGMA temp_store = MEMORY');
      },
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE matches (
            id TEXT PRIMARY KEY NOT NULL,
            played_at INTEGER NOT NULL,
            category TEXT NOT NULL,
            difficulty TEXT NOT NULL,
            is_sample INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE match_players (
            match_id TEXT NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
            player_index INTEGER NOT NULL,
            name TEXT NOT NULL,
            score INTEGER NOT NULL,
            PRIMARY KEY (match_id, player_index)
          )
        ''');
        await db.execute('''
          CREATE TABLE match_answers (
            match_id TEXT NOT NULL,
            question_index INTEGER NOT NULL,
            player_index INTEGER NOT NULL,
            question TEXT NOT NULL,
            selected_answer TEXT,
            correct_answer TEXT NOT NULL,
            outcome TEXT NOT NULL,
            seconds INTEGER NOT NULL,
            PRIMARY KEY (match_id, question_index),
            FOREIGN KEY (match_id, player_index)
              REFERENCES match_players(match_id, player_index) ON DELETE CASCADE
          )
        ''');
        await db.execute(
          'CREATE INDEX matches_played_at ON matches (played_at DESC)',
        );
        await db.execute(
          'CREATE INDEX match_answers_player '
          'ON match_answers (match_id, player_index)',
        );
        await _createQuestionCache(db);
        await _createPendingScores(db);
        await _createPlayersAndPacks(db);
        await _addScoreOwnership(db);
        await _addMatchOwnership(db);
        await _addQueuedNickname(db);
        await _createOfflineSharing(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createQuestionCache(db);
        if (oldVersion < 3) await _createPendingScores(db);
        if (oldVersion < 4) await _createPlayersAndPacks(db);
        if (oldVersion < 5) await _addScoreOwnership(db);
        if (oldVersion < 6) await _addMatchOwnership(db);
        if (oldVersion < 7) await _addQueuedNickname(db);
        if (oldVersion < 8) await _createOfflineSharing(db);
      },
    );
  }

  static Future<void> _createQuestionCache(Database db) async {
    await db.execute('''
      CREATE TABLE categories (
        name TEXT PRIMARY KEY NOT NULL,
        api_id INTEGER UNIQUE
      )
    ''');
    await db.execute('''
      CREATE TABLE cached_questions (
        question TEXT PRIMARY KEY NOT NULL,
        category TEXT NOT NULL REFERENCES categories(name),
        difficulty TEXT NOT NULL,
        answers TEXT NOT NULL,
        correct_answer TEXT NOT NULL,
        used INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute(
      'CREATE INDEX questions_by_category '
      'ON cached_questions (category, used, difficulty)',
    );
  }

  static Future<void> _createPendingScores(Database db) async {
    await db.execute('''
      CREATE TABLE pending_scores (
        match_id TEXT PRIMARY KEY NOT NULL,
        player_index INTEGER NOT NULL,
        FOREIGN KEY (match_id, player_index)
          REFERENCES match_players(match_id, player_index) ON DELETE CASCADE
      )
    ''');
  }

  static Future<void> _createPlayersAndPacks(Database db) async {
    await db.execute('''
      CREATE TABLE players (
        uid TEXT PRIMARY KEY NOT NULL,
        display_name TEXT,
        email TEXT,
        is_guest INTEGER NOT NULL CHECK (is_guest IN (0, 1))
      )
    ''');
    await db.execute('''
      CREATE TABLE question_packs (
        id INTEGER PRIMARY KEY,
        owner_uid TEXT NOT NULL REFERENCES players(uid) ON DELETE CASCADE,
        title TEXT NOT NULL CHECK (length(trim(title)) > 0),
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX packs_by_owner ON question_packs '
      '(owner_uid, updated_at DESC, id DESC)',
    );
    await db.execute('''
      CREATE TABLE pack_questions (
        pack_id INTEGER NOT NULL REFERENCES question_packs(id) ON DELETE CASCADE,
        position INTEGER NOT NULL CHECK (position >= 0),
        question TEXT NOT NULL CHECK (length(trim(question)) > 0),
        answers TEXT NOT NULL,
        correct_index INTEGER NOT NULL CHECK (correct_index BETWEEN 0 AND 3),
        PRIMARY KEY (pack_id, position)
      )
    ''');
  }

  static Future<void> _addScoreOwnership(Database db) async {
    await db.execute(
      'ALTER TABLE pending_scores ADD COLUMN owner_uid TEXT '
      'REFERENCES players(uid)',
    );
    await db.execute('ALTER TABLE pending_scores ADD COLUMN challenge_id TEXT');
    await db.execute(
      'CREATE INDEX pending_scores_owner ON pending_scores (owner_uid)',
    );
  }

  /// A nickname chosen offline waits here until it can be uploaded.
  static Future<void> _addQueuedNickname(Database db) =>
      db.execute('ALTER TABLE players ADD COLUMN queued_nickname TEXT');

  /// Saved friend challenges, and packs shared offline.
  static Future<void> _createOfflineSharing(Database db) async {
    await db.execute('''
      CREATE TABLE challenges (
        id TEXT PRIMARY KEY NOT NULL,
        sender_uid TEXT NOT NULL,
        recipient_uid TEXT NOT NULL,
        category TEXT NOT NULL,
        difficulty TEXT NOT NULL,
        questions TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        status TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX challenges_sent ON challenges (sender_uid)');
    await db.execute(
      'CREATE INDEX challenges_received ON challenges (recipient_uid)',
    );
    await db.execute('''
      CREATE TABLE pending_shares (
        code TEXT PRIMARY KEY NOT NULL,
        pack_id INTEGER NOT NULL
          REFERENCES question_packs(id) ON DELETE CASCADE
      )
    ''');
  }

  static Future<void> _addMatchOwnership(Database db) async {
    await db.execute(
      'ALTER TABLE matches ADD COLUMN owner_uid TEXT REFERENCES players(uid)',
    );
    // Older matches only have a known owner if their score is still queued.
    await db.execute('''
      UPDATE matches SET owner_uid = (
        SELECT owner_uid FROM pending_scores WHERE match_id = matches.id
      )
    ''');
    await db.execute(
      'CREATE INDEX matches_by_owner ON matches (owner_uid, played_at DESC)',
    );
  }
}
