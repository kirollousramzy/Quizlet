import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/local/player_store.dart';
import '../data/local/quiz_database.dart';

class PlayerRepository {
  /// [local] and [db] can be replaced in tests.
  PlayerRepository({PlayerStore? local, FirebaseFirestore? db})
    : _local = local ?? PlayerStore(),
      _db = db ?? FirebaseFirestore.instance;

  final PlayerStore _local;
  final FirebaseFirestore _db;

  /// Unlocks the encrypted database when the app starts.
  static Future<void> openDatabase() => QuizDatabase.open();

  Future<LocalPlayer> open(LocalPlayer account) async {
    final saved = await _local.load(account.uid);
    final player = account.withNickname(saved?.displayName);
    await _local.save(player);
    return player;
  }

  Stream<LocalPlayer> watchProfile(LocalPlayer player) {
    return _db
        .collection('players')
        .doc(player.uid)
        .snapshots()
        .where((doc) => doc.exists && !doc.metadata.hasPendingWrites)
        .asyncMap((doc) async {
          // A newer nickname chosen offline wins until it is uploaded.
          final updated = player.withNickname(
            await _local.queuedNickname(player.uid) ??
                doc.data()!['nickname'] as String,
          );
          await _local.save(updated);
          return updated;
        });
  }

  /// Saves the nickname online, or queues it when there is no connection.
  /// Returns false if another player has it.
  Future<bool> saveNickname(String uid, String name) async {
    var queued = false;
    try {
      if (!await reserveNickname(uid, name)) return false;
    } on FirebaseException catch (error) {
      if (error.code != 'unavailable' && error.code != 'deadline-exceeded') {
        rethrow;
      }
      queued = true;
    }
    await _local.setNickname(uid, name, queued: queued);
    return true;
  }

  /// Uploads a queued nickname. Returns false if it was taken meanwhile; the
  /// player then gets the last online name back.
  Future<bool> uploadQueuedNickname(String uid) async {
    final name = await _local.queuedNickname(uid);
    if (name == null) return true;
    final claimed = await reserveNickname(uid, name);
    await _local.setNickname(uid, claimed ? name : null);
    return claimed;
  }

  // Claim the new name and release the old one together, even on two devices.
  Future<bool> reserveNickname(String uid, String name) {
    final profile = _db.collection('players').doc(uid);
    final names = _db.collection('nicknames');
    final key = name.toLowerCase();
    final claim = names.doc('n_$key');

    return _db.runTransaction<bool>((transaction) async {
      final current = await transaction.get(profile);
      final previous = current.data()?['nickname'] as String?;
      final oldKey = previous?.toLowerCase();
      if (oldKey != key) {
        if ((await transaction.get(claim)).exists) return false;
        transaction.set(claim, {'uid': uid});
        if (oldKey != null) transaction.delete(names.doc('n_$oldKey'));
      }
      transaction.set(profile, {'nickname': name});
      return true;
    }, timeout: const Duration(seconds: 12));
  }
}
