import 'package:quizlet/data/local/challenge_cache.dart';
import 'package:quizlet/models/friend_challenge.dart';

/// Keeps the challenges in memory, because SQLite needs a device.
class FakeChallengeCache implements ChallengeCache {
  final rows = <String, FriendChallenge>{};
  final statuses = <String, ChallengeStatus>{};

  @override
  Future<void> save(List<FriendChallenge> challenges) async {
    for (final challenge in challenges) {
      rows[challenge.id] = challenge;
      statuses[challenge.id] = challenge.status;
    }
  }

  @override
  Future<List<FriendChallenge>> load(String uid) async => [
    for (final row in rows.values)
      if (row.senderUid == uid || row.recipientUid == uid) row,
  ];

  @override
  Future<FriendChallenge?> find(String id) async => rows[id];

  @override
  Future<void> setStatus(String id, ChallengeStatus status) async =>
      statuses[id] = status;
}
