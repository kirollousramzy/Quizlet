import 'dart:convert';

import 'package:sqflite_sqlcipher/sqflite.dart';

import '../../models/friend_challenge.dart';
import 'quiz_database.dart';

/// Friend challenges on the phone, so they open offline. Challenges sent
/// offline wait here until they are uploaded.
class ChallengeCache {
  Future<void> save(List<FriendChallenge> challenges) async {
    final db = await QuizDatabase.open();
    final batch = db.batch();
    for (final challenge in challenges) {
      batch.insert('challenges', {
        'id': challenge.id,
        'sender_uid': challenge.senderUid,
        'recipient_uid': challenge.recipientUid,
        'category': challenge.category,
        'difficulty': challenge.difficulty,
        'questions': jsonEncode(challenge.questions),
        'created_at': challenge.createdAt?.millisecondsSinceEpoch ?? 0,
        'status': challenge.status.name,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  /// The challenges [uid] sent or received, newest first.
  Future<List<FriendChallenge>> load(String uid) =>
      _query('sender_uid = ? OR recipient_uid = ?', [uid, uid]);

  Future<FriendChallenge?> find(String id) async =>
      (await _query('id = ?', [id])).firstOrNull;

  Future<void> setStatus(String id, ChallengeStatus status) async {
    final db = await QuizDatabase.open();
    await db.update(
      'challenges',
      {'status': status.name},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<FriendChallenge>> _query(String where, List<Object> args) async {
    final db = await QuizDatabase.open();
    final rows = await db.query(
      'challenges',
      where: where,
      whereArgs: args,
      orderBy: 'created_at DESC',
    );
    return [
      for (final row in rows)
        FriendChallenge(
          id: row['id'] as String,
          senderUid: row['sender_uid'] as String,
          recipientUid: row['recipient_uid'] as String,
          category: row['category'] as String,
          difficulty: row['difficulty'] as String,
          questions: jsonDecode(row['questions'] as String) as List,
          createdAt: DateTime.fromMillisecondsSinceEpoch(
            row['created_at'] as int,
          ),
          status: ChallengeStatus.values.byName(row['status'] as String),
        ),
    ];
  }
}
