import 'package:flutter/foundation.dart';

import '../models/daily_progress.dart';
import '../models/game_settings.dart';
import '../repositories/match_repository.dart';
import '../repositories/trivia_repository.dart';

/// View-model of the daily challenge: today's category, its settings and
/// whether the player has already played it today.
class DailyChallengeViewModel extends ChangeNotifier {
  /// [repository] and [clock] can be replaced in tests.
  DailyChallengeViewModel({
    required this.uid,
    MatchRepository? repository,
    DateTime Function()? clock,
  }) : _repository = repository ?? MatchRepository(),
       _clock = clock ?? DateTime.now;

  static const questionCount = 10;

  final String uid;
  final MatchRepository _repository;
  final DateTime Function() _clock;

  late Future<DailyProgress> progress = _repository.loadDaily(uid);
  bool _disposed = false;

  DateTime get now => _clock();

  /// Every player gets the same category on the same day.
  static MapEntry<int, String> categoryFor(DateTime day) {
    final categories = TriviaRepository.basicCategories.entries.toList();
    final date = DateTime.utc(day.year, day.month, day.day);
    final index =
        (date.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay) %
        categories.length;
    return categories[index];
  }

  MapEntry<int, String> get category => categoryFor(now);

  GameSettings get settings => GameSettings(
    category: category.value,
    categoryId: category.key,
    difficulty: 'Any difficulty',
    questionCount: questionCount,
    playerNames: const [],
  );

  bool playedToday(DailyProgress value) => value.playedToday(now);

  /// Loads the progress again, after an error or a finished round.
  void refresh() {
    progress = _repository.loadDaily(uid);
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
