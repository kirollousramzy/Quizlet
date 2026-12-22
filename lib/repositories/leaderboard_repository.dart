import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/leaderboard_week.dart';

class RankedPlayer {
  const RankedPlayer(this.uid, this.name, this.points, this.rank);

  final String uid;
  final String name;
  final int points;
  final int rank;
}

class LeaderboardRepository {
  /// [db] can be replaced in tests.
  LeaderboardRepository({FirebaseFirestore? db}) : _injectedDb = db;

  final FirebaseFirestore? _injectedDb;
  // Connects on first use, because guests never load the rankings.
  late final _db = _injectedDb ?? FirebaseFirestore.instance;
  static const _online = GetOptions(source: Source.server);
  static const limit = 10;

  /// The top ten of the global or this week's ranking, plus the player
  /// [uid] with their own rank if they are not in the top ten.
  Future<List<RankedPlayer>> load(
    String uid, {
    required bool weekly,
    DateTime? now,
  }) async {
    final week = leaderboardWeek(now ?? DateTime.now());
    final scores = _db.collection(
      weekly ? 'weekly_leaderboards/$week/entries' : 'global_leaderboard',
    );
    final top = await scores
        .orderBy('points', descending: true)
        .limit(limit)
        .get(_online);

    final rows = <Future<RankedPlayer?>>[];
    int? previousPoints;
    var rank = 0;
    for (final doc in top.docs) {
      final points = doc.data()['points'] as int;
      if (points != previousPoints) rank = rows.length + 1;
      rows.add(_player(doc.id, points, rank));
      previousPoints = points;
    }

    // Look up your rank while the top ten nicknames are loading.
    if (top.docs.length == limit && !top.docs.any((doc) => doc.id == uid)) {
      rows.add(_myRank(scores, uid));
    }
    return (await Future.wait(rows)).whereType<RankedPlayer>().toList();
  }

  Future<RankedPlayer?> _myRank(
    CollectionReference<Map<String, dynamic>> scores,
    String uid,
  ) async {
    final mine = await scores.doc(uid).get(_online);
    if (!mine.exists) return null;
    final points = mine.data()!['points'] as int;
    final ahead = await scores
        .where('points', isGreaterThan: points)
        .count()
        .get();
    return _player(uid, points, ahead.count! + 1);
  }

  Future<RankedPlayer> _player(String uid, int points, int rank) async {
    final profile = await _db.collection('players').doc(uid).get(_online);
    final name = profile.data()?['nickname'] as String? ?? 'Player';
    return RankedPlayer(uid, name, points, rank);
  }
}
