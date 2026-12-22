class DailyProgress {
  const DailyProgress(this.lastDay, this.days);

  final String? lastDay;
  final int days;

  bool playedToday(DateTime now) => lastDay == dateKey(now);

  bool atRisk(DateTime now) =>
      days > 0 &&
      lastDay == dateKey(DateTime(now.year, now.month, now.day - 1));

  int streak(DateTime now) => playedToday(now) || atRisk(now) ? days : 0;

  static String dateKey(DateTime day) => day.toIso8601String().split('T').first;
}
