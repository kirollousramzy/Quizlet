/// Correct answers out of all answers, for one category or one match.
class AccuracyPoint {
  const AccuracyPoint({
    required this.label,
    required this.correct,
    required this.total,
  });

  final String label;
  final int correct;
  final int total;

  double get ratio => total == 0 ? 0 : correct / total;
  int get percent => (ratio * 100).round();
}

/// The data behind the accuracy charts on the profile.
class AccuracyStats {
  const AccuracyStats({
    required this.byCategory,
    required this.recentMatches,
    required this.outcomes,
  });

  static const empty = AccuracyStats(
    byCategory: [],
    recentMatches: [],
    outcomes: {},
  );

  /// Categories with the most answers first.
  final List<AccuracyPoint> byCategory;

  /// The latest solo matches, oldest first, for the trend line.
  final List<AccuracyPoint> recentMatches;

  /// How many answers were correct, incorrect, skipped or timed out.
  final Map<String, int> outcomes;

  int get totalAnswers => outcomes.values.fold(0, (sum, n) => sum + n);
  int get correctAnswers => outcomes['correct'] ?? 0;
  bool get isEmpty => totalAnswers == 0;

  int get overallPercent =>
      isEmpty ? 0 : (correctAnswers * 100 / totalAnswers).round();
}
