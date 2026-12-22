import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/game_engine.dart';
import '../models/game_settings.dart';
import '../models/match_result.dart';
import '../models/trivia_question.dart';
import '../repositories/trivia_repository.dart';

/// View-model of a round: loads the questions, runs the countdown, scores
/// answers and lifelines, and builds the [MatchResult] at the end.
class QuestionViewModel extends ChangeNotifier {
  /// [trivia] can be replaced in tests.
  QuestionViewModel({
    required this.settings,
    this.loadQuestions,
    this.challengeId,
    TriviaRepository? trivia,
  }) : _injectedTrivia = trivia,
       players = settings.playerNames.isEmpty
           ? const ['You']
           : settings.playerNames {
    _scores = List.filled(players.length, 0);
    _streaks = StreakTracker(players.length);
  }

  static const questionSeconds = 20;

  final GameSettings settings;
  final Future<List<TriviaQuestion>> Function(GameSettings)? loadQuestions;
  final String? challengeId;
  final List<String> players;
  final TriviaRepository? _injectedTrivia;
  late final TriviaRepository _trivia = _injectedTrivia ?? TriviaRepository();

  late final List<int> _scores;
  late final StreakTracker _streaks;
  final _game = GameStateMachine();
  final _usedFiftyFifty = <int>{};
  final _usedSkip = <int>{};
  final _answers = <MatchAnswer>[];
  final hiddenAnswers = <String>{};

  /// Called each time a question is shown, so the screen can read it aloud.
  VoidCallback? onQuestionStarted;

  /// Called when a question is answered, skipped or runs out of time.
  VoidCallback? onQuestionEnded;

  List<TriviaQuestion> questions = const [];
  String? error;
  String? selectedAnswer;

  /// The outcome label of the current question, null until it is answered.
  String? feedback;
  int index = 0;
  int secondsLeft = questionSeconds;
  bool usingSamples = false;
  bool offline = false;

  Timer? _timer;
  bool _disposed = false;

  int get player => index % players.length;
  TriviaQuestion get question => questions[index];
  bool get isPack => loadQuestions != null && challengeId == null;
  bool get answered => feedback != null;
  bool get isLastQuestion => index + 1 == questions.length;
  int get score => _scores[player];
  int get streak => _streaks.current(player);
  bool get canUseFiftyFifty => !answered && !_usedFiftyFifty.contains(player);
  bool get canSkip => !answered && !_usedSkip.contains(player);

  /// Where the questions came from, shown under the round.
  String get sourceLabel => usingSamples
      ? 'Sample round'
      : isPack
      ? 'Custom question pack'
      : challengeId != null
      ? 'Friend challenge'
      : offline
      ? 'Offline · Saved questions from Open Trivia Database'
      : 'Questions from Open Trivia Database';

  Future<void> load() async {
    try {
      final load = loadQuestions;
      final round = load == null
          ? await _trivia.loadRound(settings)
          : (questions: await load(settings), offline: false);
      if (_disposed) return;
      if (round.questions.isEmpty) {
        throw const TriviaException('No questions could be loaded.');
      }
      questions = round.questions;
      offline = round.offline;
      _game.start();
      _startQuestion();
    } catch (problem) {
      if (_disposed) return;
      error = isPack
          ? 'Could not open this question pack.'
          : challengeId != null
          ? 'Could not load this challenge. Try again online.'
          : problem is TriviaException
          ? problem.message
          : 'Could not load questions. Check your connection and try again.';
      _notify();
    }
  }

  /// Tries to load the questions again after an error.
  void retry() {
    if (error == null) return;
    error = null;
    _notify();
    unawaited(load());
  }

  /// Plays the built-in sample questions when nothing could be loaded.
  void playSamples() {
    if (error == null) return;
    error = null;
    usingSamples = true;
    offline = false;
    questions = TriviaRepository.samples;
    _game.start();
    _startQuestion();
  }

  void _startQuestion() {
    _notify();
    onQuestionStarted?.call();
    // Only count a question when it is shown, in case the player leaves early.
    if (offline) {
      _trivia.markShown(question).catchError((Object problem) {
        debugPrint('Could not update offline progress: $problem');
      });
    }
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (timer.tick >= questionSeconds) {
        secondsLeft = 0;
        answer(null);
      } else {
        secondsLeft = questionSeconds - timer.tick;
        _notify();
      }
    });
  }

  /// Ends the current question with [choice], or with no answer when the
  /// player skips or the time runs out.
  void answer(String? choice) {
    if (answered || questions.isEmpty) return;
    _timer?.cancel();
    onQuestionEnded?.call();
    final correct = choice == question.correctAnswer;
    final outcome = switch ((correct, choice, secondsLeft)) {
      (true, _, _) => AnswerOutcome.correct,
      (_, _, 0) => AnswerOutcome.timedOut,
      (_, null, _) => AnswerOutcome.skipped,
      _ => AnswerOutcome.incorrect,
    };
    final newStreak = _streaks.record(player, correct);
    selectedAnswer = choice;
    _scores[player] += Scoring.pointsFor(
      correct: correct,
      secondsLeft: secondsLeft,
      streak: newStreak,
    );
    feedback = outcome.label;
    _answers.add(
      MatchAnswer(
        playerIndex: player,
        question: question.text,
        selectedAnswer: choice,
        correctAnswer: question.correctAnswer,
        outcome: outcome,
        seconds: questionSeconds - secondsLeft,
      ),
    );
    _notify();
  }

  void useFiftyFifty() {
    if (!canUseFiftyFifty) return;
    _usedFiftyFifty.add(player);
    hiddenAnswers.addAll(fiftyFiftyHidden(question));
    _notify();
  }

  void skip() {
    if (!canSkip) return;
    _usedSkip.add(player);
    answer(null);
  }

  /// Moves to the next question. Returns the result after the last one,
  /// otherwise null.
  MatchResult? next() {
    if (!answered || _game.isFinished) return null;
    if (isLastQuestion) {
      _game.finish();
      return MatchResult(
        playedAt: DateTime.now(),
        category: usingSamples ? 'Mixed trivia' : settings.category,
        difficulty: usingSamples ? 'Mixed difficulty' : settings.difficulty,
        isSample: usingSamples,
        players: [
          for (var i = 0; i < players.length; i++)
            MatchPlayer(name: players[i], score: _scores[i]),
        ],
        answers: List.unmodifiable(_answers),
      );
    }
    index++;
    secondsLeft = questionSeconds;
    selectedAnswer = null;
    feedback = null;
    hiddenAnswers.clear();
    _startQuestion();
    return null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
