import 'package:flutter/foundation.dart';

import '../models/game_settings.dart';
import '../data/api/trivia_api.dart';
import '../data/local/sample_questions.dart';
import '../data/local/trivia_cache.dart';
import '../models/trivia_question.dart';

export '../data/api/trivia_api.dart' show TriviaException;

class TriviaRepository {
  /// [api] and [cache] can be replaced in tests.
  TriviaRepository({TriviaApi? api, TriviaCache? cache})
    : _api = api ?? TriviaApi.shared,
      _cache = cache ?? TriviaCache();

  static final basicCategories = TriviaApi.basicCategories;
  static const samples = sampleQuestions;

  final TriviaApi _api;
  final TriviaCache _cache;

  Future<({Map<int, String> categories, bool offline})> loadCategories() async {
    try {
      final categories = await _api.fetchCategories();
      try {
        await _cache.saveCategories(categories);
      } catch (error) {
        debugPrint('Could not save categories: $error');
      }
      return (categories: categories, offline: false);
    } on TriviaException {
      final saved = await _cache.loadCategories();
      if (saved.isEmpty) rethrow;
      return (categories: saved, offline: true);
    }
  }

  Future<({List<TriviaQuestion> questions, bool offline})> loadRound(
    GameSettings settings,
  ) async {
    try {
      final questions = await _api.fetchQuestions(settings);
      try {
        await _cache.saveQuestions(questions);
      } catch (error) {
        // A storage problem should not stop an online round.
        debugPrint('Could not save questions: $error');
      }
      return (questions: questions, offline: false);
    } on TriviaException catch (error) {
      if (!error.canUseCache) rethrow;
      final saved = await _cache.loadQuestions(settings);
      if (saved.length < settings.questionCount) {
        throw const TriviaException(
          'Not enough saved questions for this round. '
          'Try fewer questions, change the filters or reconnect.',
        );
      }
      return (questions: saved, offline: true);
    }
  }

  Future<void> markShown(TriviaQuestion question) => _cache.markShown(question);
}
