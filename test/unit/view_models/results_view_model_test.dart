import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quizlet/data/local/daily_progress.dart';
import 'package:quizlet/data/local/match_history_store.dart';
import 'package:quizlet/models/match_result.dart';
import 'package:quizlet/data/local/player_store.dart';
import 'package:quizlet/view_models/results_view_model.dart';
import 'package:quizlet/view_models/score_sync_controller.dart';
import 'package:quizlet/repositories/match_repository.dart';

class MockMatchHistoryStore extends Mock implements MatchHistoryStore {}

class MockDailyProgressStore extends Mock implements DailyProgressStore {}

class MockScoreSync extends Mock implements ScoreSyncController {}

const owner = LocalPlayer(uid: 'me', isGuest: false);

MatchResult result({bool isSample = false}) => MatchResult(
  playedAt: DateTime(2026, 12, 16),
  category: 'Science',
  difficulty: 'Easy',
  isSample: isSample,
  players: const [MatchPlayer(name: 'You', score: 42)],
  answers: const [
    MatchAnswer(
      playerIndex: 0,
      question: 'Largest planet?',
      selectedAnswer: 'Jupiter',
      correctAnswer: 'Jupiter',
      outcome: AnswerOutcome.correct,
      seconds: 3,
    ),
    MatchAnswer(
      playerIndex: 0,
      question: 'Capital of Egypt?',
      selectedAnswer: null,
      correctAnswer: 'Cairo',
      outcome: AnswerOutcome.timedOut,
      seconds: 20,
    ),
  ],
);

void main() {
  late MockMatchHistoryStore history;
  late MockDailyProgressStore daily;
  late MockScoreSync sync;

  setUpAll(() {
    registerFallbackValue(result());
    registerFallbackValue(owner);
    registerFallbackValue(DateTime(2026));
  });

  setUp(() {
    history = MockMatchHistoryStore();
    daily = MockDailyProgressStore();
    sync = MockScoreSync();
    when(
      () => history.save(
        any(),
        owner: any(named: 'owner'),
        isPack: any(named: 'isPack'),
        challengeId: any(named: 'challengeId'),
      ),
    ).thenAnswer((_) async {});
    when(() => daily.record(any(), any())).thenAnswer((_) async {});
    when(() => sync.ownerUid).thenReturn('me');
    when(() => sync.sync()).thenAnswer((_) async {});
  });

  ResultsViewModel model({
    MatchResult? match,
    LocalPlayer? player = owner,
    bool isPack = false,
    String? challengeId,
    String? dailyUid,
    DateTime? dailyDate,
    void Function()? onSaved,
  }) {
    final created = ResultsViewModel(
      result: match ?? result(),
      owner: player,
      isPack: isPack,
      challengeId: challengeId,
      dailyOwnerUid: dailyUid,
      dailyDate: dailyDate,
      onSaved: onSaved,
      sync: sync,
      repository: MatchRepository(history: history, daily: daily),
    );
    addTearDown(created.dispose);
    return created;
  }

  test('works out the summary of the round', () {
    final results = model(player: null);

    expect(results.isSolo, isTrue);
    expect(results.correctCount, 1);
    expect(results.totalSeconds, 23);
    expect(results.accuracy, 0.5);
  });

  test('does not save a round without an owner', () {
    final results = model(player: null);

    expect(results.saveRequest, isNull);
    verifyNever(
      () => history.save(
        any(),
        owner: any(named: 'owner'),
        isPack: any(named: 'isPack'),
        challengeId: any(named: 'challengeId'),
      ),
    );
  });

  test('saves the match, starts the score sync and reports it', () async {
    var saved = false;
    final match = result();

    await model(match: match, onSaved: () => saved = true).saveRequest;

    verify(
      () => history.save(match, owner: owner, isPack: false, challengeId: null),
    ).called(1);
    verify(() => sync.sync()).called(1);
    expect(saved, isTrue);
  });

  test('keeps the challenge id with a challenge round', () async {
    await model(challengeId: 'c1').saveRequest;

    verify(
      () => history.save(
        any(),
        owner: owner,
        isPack: false,
        challengeId: 'c1',
      ),
    ).called(1);
  });

  test('a question pack round is not synced to the leaderboard', () async {
    await model(isPack: true).saveRequest;

    verifyNever(() => sync.sync());
  });

  test('does not sync for a different signed-in player', () async {
    when(() => sync.ownerUid).thenReturn('someone else');

    await model().saveRequest;

    verifyNever(() => sync.sync());
  });

  test('records the daily challenge streak', () async {
    final day = DateTime(2026, 12, 16);

    await model(dailyUid: 'me', dailyDate: day).saveRequest;

    verify(() => daily.record('me', day)).called(1);
  });

  test('a sample round does not count for the daily streak', () async {
    await model(
      match: result(isSample: true),
      dailyUid: 'me',
      dailyDate: DateTime(2026, 12, 16),
    ).saveRequest;

    verifyNever(() => daily.record(any(), any()));
  });

  test('a failed save can be retried', () async {
    when(
      () => history.save(
        any(),
        owner: any(named: 'owner'),
        isPack: any(named: 'isPack'),
        challengeId: any(named: 'challengeId'),
      ),
    ).thenAnswer((_) async => throw StateError('locked'));
    final results = model();
    await expectLater(results.saveRequest, throwsA(isA<StateError>()));

    when(
      () => history.save(
        any(),
        owner: any(named: 'owner'),
        isPack: any(named: 'isPack'),
        challengeId: any(named: 'challengeId'),
      ),
    ).thenAnswer((_) async {});
    var notified = false;
    results.addListener(() => notified = true);
    results.retrySave();

    await expectLater(results.saveRequest, completes);
    expect(notified, isTrue);
  });
}
