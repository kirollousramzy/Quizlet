import 'quiz_database.dart';
import '../../models/accuracy_stats.dart';

export '../../models/accuracy_stats.dart';

/// Reads accuracy from the match_answers table. Only solo rounds count,
/// because in pass-and-play the answers belong to several people.
class AccuracyStore {
  static const _soloMatches = '''
    m.owner_uid = ?
    AND NOT EXISTS (
      SELECT 1 FROM match_players AS p
      WHERE p.match_id = m.id AND p.player_index > 0
    )
  ''';

  Future<AccuracyStats> load(
    String ownerUid, {
    int categories = 6,
    int matches = 10,
  }) async {
    final db = await QuizDatabase.open();
    final categoryRows = await db.rawQuery(
      '''
      SELECT m.category AS label, COUNT(*) AS total,
             SUM(a.outcome = 'correct') AS correct
      FROM matches AS m
      JOIN match_answers AS a ON a.match_id = m.id
      WHERE $_soloMatches
      GROUP BY m.category
      ORDER BY total DESC, m.category
      LIMIT ?
    ''',
      [ownerUid, categories],
    );
    final matchRows = await db.rawQuery(
      '''
      SELECT m.id, m.played_at, COUNT(*) AS total,
             SUM(a.outcome = 'correct') AS correct
      FROM matches AS m
      JOIN match_answers AS a ON a.match_id = m.id
      WHERE $_soloMatches
      GROUP BY m.id
      ORDER BY m.played_at DESC, m.id DESC
      LIMIT ?
    ''',
      [ownerUid, matches],
    );
    final outcomeRows = await db.rawQuery(
      '''
      SELECT a.outcome, COUNT(*) AS total
      FROM matches AS m
      JOIN match_answers AS a ON a.match_id = m.id
      WHERE $_soloMatches
      GROUP BY a.outcome
    ''',
      [ownerUid],
    );

    return AccuracyStats(
      byCategory: [
        for (final row in categoryRows)
          AccuracyPoint(
            label: row['label'] as String,
            correct: (row['correct'] as int?) ?? 0,
            total: row['total'] as int,
          ),
      ],
      recentMatches: [
        for (final row in matchRows.reversed)
          AccuracyPoint(
            label: _shortDate(row['played_at'] as int),
            correct: (row['correct'] as int?) ?? 0,
            total: row['total'] as int,
          ),
      ],
      outcomes: {
        for (final row in outcomeRows)
          row['outcome'] as String: row['total'] as int,
      },
    );
  }

  static String _shortDate(int millis) {
    final date = DateTime.fromMillisecondsSinceEpoch(millis);
    return '${date.day}/${date.month}';
  }
}
