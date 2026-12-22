import 'quiz_database.dart';

class LocalPlayer {
  const LocalPlayer({
    required this.uid,
    required this.isGuest,
    this.displayName,
    this.email,
  });

  final String uid;
  final bool isGuest;
  final String? displayName;
  final String? email;

  LocalPlayer withNickname(String? name) =>
      LocalPlayer(uid: uid, isGuest: isGuest, displayName: name, email: email);
}

class PlayerStore {
  Future<void> save(LocalPlayer player) async {
    final db = await QuizDatabase.open();
    final values = {
      'display_name': player.displayName,
      'email': player.email,
      'is_guest': player.isGuest ? 1 : 0,
    };

    // Keep the existing player row so updating a profile preserves their packs.
    await db.transaction((txn) async {
      final updated = await txn.update(
        'players',
        values,
        where: 'uid = ?',
        whereArgs: [player.uid],
      );
      if (updated == 0) {
        await txn.insert('players', {'uid': player.uid, ...values});
      }
    });
  }

  /// The nickname chosen offline that is not uploaded yet.
  Future<String?> queuedNickname(String uid) async {
    final db = await QuizDatabase.open();
    final rows = await db.query('players', where: 'uid = ?', whereArgs: [uid]);
    return rows.firstOrNull?['queued_nickname'] as String?;
  }

  /// Saves [name] and queues it for upload, or empties the queue if it is
  /// not [queued].
  Future<void> setNickname(String uid, String? name, {bool queued = false}) async {
    final db = await QuizDatabase.open();
    await db.update(
      'players',
      {'display_name': name, 'queued_nickname': queued ? name : null},
      where: 'uid = ?',
      whereArgs: [uid],
    );
  }

  Future<LocalPlayer?> load(String uid) async {
    final db = await QuizDatabase.open();
    final rows = await db.query('players', where: 'uid = ?', whereArgs: [uid]);
    if (rows.isEmpty) return null;
    final row = rows.single;
    return LocalPlayer(
      uid: row['uid'] as String,
      displayName: row['display_name'] as String?,
      email: row['email'] as String?,
      isGuest: row['is_guest'] == 1,
    );
  }
}
