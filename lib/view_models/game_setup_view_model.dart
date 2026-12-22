import 'package:flutter/foundation.dart';

import '../models/game_settings.dart';
import '../data/api/trivia_api.dart';
import '../repositories/trivia_repository.dart';

/// View-model of the game setup form: the categories from the API and the
/// chosen category, difficulty, question count and players.
class GameSetupViewModel extends ChangeNotifier {
  /// [trivia] can be replaced in tests.
  GameSetupViewModel({
    TriviaRepository? trivia,
    bool initialPassAndPlay = false,
  }) : _injectedTrivia = trivia,
       passAndPlay = initialPassAndPlay;

  static const anyCategory = 0;
  static const difficulties = ['Any difficulty', 'Easy', 'Medium', 'Hard'];
  static const questionCounts = [5, 10, 15, 20, 25, 30, 35, 40, 45, 50];
  static const playerCounts = [2, 3, 4];

  final TriviaRepository? _injectedTrivia;
  late final TriviaRepository _trivia = _injectedTrivia ?? TriviaRepository();

  Map<int, String> categories = TriviaApi.basicCategories;
  int categoryId = anyCategory;
  bool loadingCategories = true;
  bool categoryLoadFailed = false;

  /// True when the categories came from the offline cache.
  bool savedCategories = false;
  String difficulty = 'Any difficulty';
  int questionCount = 10;
  int playerCount = 2;
  bool passAndPlay;

  bool _disposed = false;

  List<int> get categoryChoices => [anyCategory, ...categories.keys];

  String categoryName(int id) => categories[id] ?? 'Any category';

  Future<void> loadCategories() async {
    loadingCategories = true;
    _notify();
    try {
      final result = await _trivia.loadCategories();
      categories = result.categories;
      savedCategories = result.offline;
      if (!categories.containsKey(categoryId)) categoryId = anyCategory;
      categoryLoadFailed = false;
    } catch (_) {
      categoryLoadFailed = true;
    }
    loadingCategories = false;
    _notify();
  }

  void selectCategory(int id) => _set(() => categoryId = id);
  void selectDifficulty(String value) => _set(() => difficulty = value);
  void selectQuestionCount(int value) => _set(() => questionCount = value);
  void selectPlayerCount(int value) => _set(() {
    playerCount = value;
    _keepTurnsEven();
  });
  void selectPassAndPlay(bool value) => _set(() {
    passAndPlay = value;
    _keepTurnsEven();
  });

  /// In pass-and-play every player must get the same number of questions.
  List<int> get questionChoices => passAndPlay
      ? questionCounts.where((count) => count % playerCount == 0).toList()
      : questionCounts;

  void _keepTurnsEven() {
    if (questionChoices.contains(questionCount)) return;
    questionCount = questionChoices.firstWhere(
      (count) => count > questionCount,
      orElse: () => questionChoices.last,
    );
  }

  /// Checks one pass-and-play name against all the typed [names].
  /// Names must be filled in and different, ignoring case and spaces.
  String? validateName(String? text, List<String> names) {
    final name = text?.trim().toLowerCase() ?? '';
    if (name.isEmpty) return 'Enter a player name';
    final matching = names
        .take(playerCount)
        .where((other) => other.trim().toLowerCase() == name);
    return matching.length > 1 ? 'Use a different name' : null;
  }

  /// The settings of the round, with the trimmed player [names].
  GameSettings buildSettings(List<String> names) => GameSettings(
    category: categoryName(categoryId),
    categoryId: categoryId == anyCategory ? null : categoryId,
    difficulty: difficulty,
    questionCount: questionCount,
    playerNames: passAndPlay
        ? List.unmodifiable(names.take(playerCount).map((name) => name.trim()))
        : const [],
  );

  void _set(VoidCallback change) {
    change();
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
