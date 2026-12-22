import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:quizlet/data/firebase/challenge_store.dart';
import 'package:quizlet/data/firebase/firestore_score_store.dart';
import 'package:quizlet/data/local/accuracy_store.dart';
import 'package:quizlet/models/game_settings.dart';
import 'package:quizlet/data/local/match_history_store.dart';
import 'package:quizlet/data/local/pending_score_store.dart';
import 'package:quizlet/repositories/challenge_repository.dart';
import 'package:quizlet/repositories/player_repository.dart';
import 'package:quizlet/repositories/score_repository.dart';
import 'package:quizlet/data/local/player_store.dart';
import 'package:quizlet/view_models/challenge_details_view_model.dart';
import 'package:quizlet/view_models/profile_view_model.dart';
import 'package:quizlet/views/screens/challenge_details_screen.dart';
import 'package:quizlet/views/screens/question_screen.dart';
import 'package:quizlet/data/local/quiz_database.dart';
import 'package:quizlet/data/local/trivia_cache.dart';
import 'package:quizlet/models/trivia_question.dart';

class _LocalPlayers extends Mock implements PlayerRepository {}

// A category name that the API does not use. Questions for it are saved in
// the cache first, so the round also works when the phone is offline.
const _category = 'Integration Test';

const _settings = GameSettings(
  category: _category,
  difficulty: 'Any difficulty',
  questionCount: 5,
  playerNames: [],
);

List<TriviaQuestion> _cachedQuestions() => [
  for (var i = 0; i < 5; i++)
    TriviaQuestion(
      text: 'Integration test question $i?',
      answers: ['Right $i', 'Wrong $i.1', 'Wrong $i.2', 'Wrong $i.3'],
      correctAnswer: 'Right $i',
      category: _category,
      difficulty: 'easy',
    ),
];

/// Pumps frames until [finder] shows something, for work that takes real
/// time such as API calls and database writes.
Future<void> _pumpUntil(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 60),
}) async {
  final end = DateTime.now().add(timeout);
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(end)) {
      fail('Timed out waiting for $finder');
    }
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _tapText(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.tap(finder.first);
  await tester.pump();
}

/// Answers every question with option A and finishes the round.
Future<void> _playRound(WidgetTester tester, int questions) async {
  for (var i = 0; i < questions; i++) {
    await _pumpUntil(tester, find.text('Question ${i + 1} of $questions'));
    await _tapText(tester, find.textContaining(RegExp(r'^A\. ')));
    await _tapText(
      tester,
      find.text(i + 1 == questions ? 'Finish round' : 'Next question'),
    );
  }
}

Future<void> _startRound(
  WidgetTester tester,
  LocalPlayer owner,
  GameSettings settings, {
  Widget? screen,
}) async {
  final players = _LocalPlayers();
  when(() => players.open(owner)).thenAnswer((_) async => owner);
  when(
    () => players.watchProfile(owner),
  ).thenAnswer((_) => const Stream.empty());
  final profile = ProfileViewModel(repository: players);
  await profile.setPlayer(owner);

  await tester.pumpWidget(
    ChangeNotifierProvider<ProfileViewModel>.value(
      value: profile,
      child: MaterialApp(home: screen ?? QuestionScreen(settings: settings)),
    ),
  );
}

Future<void> _deleteTestData(String uid) async {
  final db = await QuizDatabase.open();
  await db.delete('matches', where: 'owner_uid = ?', whereArgs: [uid]);
  await db.delete('challenges', where: 'recipient_uid = ?', whereArgs: [uid]);
  await db.delete('players', where: 'uid = ?', whereArgs: [uid]);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await TriviaCache().saveQuestions(_cachedQuestions());
  });

  testWidgets(
    'solo game: answer all questions, then the result is saved in history '
    'and queued for the leaderboard',
    (tester) async {
      final uid = 'integration-${DateTime.now().millisecondsSinceEpoch}';
      final owner = LocalPlayer(uid: uid, isGuest: false);
      addTearDown(() => _deleteTestData(uid));

      await _startRound(tester, owner, _settings);
      await _playRound(tester, _settings.questionCount);
      await _pumpUntil(tester, find.text('Saved to match history'));

      final history = await MatchHistoryStore.instance.loadHistory(uid);
      expect(history, hasLength(1));
      expect(history.single.playerCount, 1);

      final match = await MatchHistoryStore.instance.loadMatch(
        uid,
        history.single.id,
      );
      expect(match.answers, hasLength(_settings.questionCount));

      final queued = await PendingScoreStore().load(uid);
      expect(queued, hasLength(1));
      expect(queued.single.matchId, history.single.id);
      expect(queued.single.points, history.single.score);

      // The profile accuracy charts read the same answers.
      final accuracy = await AccuracyStore().load(uid);
      expect(accuracy.totalAnswers, _settings.questionCount);
      expect(accuracy.recentMatches, hasLength(1));
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  testWidgets(
    'pass-and-play game: saved in history but not queued for the leaderboard',
    (tester) async {
      final uid = 'integration-pp-${DateTime.now().millisecondsSinceEpoch}';
      final owner = LocalPlayer(uid: uid, isGuest: false);
      addTearDown(() => _deleteTestData(uid));
      const settings = GameSettings(
        category: _category,
        difficulty: 'Any difficulty',
        questionCount: 5,
        playerNames: ['Ana', 'Bob'],
      );

      await _startRound(tester, owner, settings);
      await _playRound(tester, settings.questionCount);
      await _pumpUntil(tester, find.text('Saved to match history'));

      final history = await MatchHistoryStore.instance.loadHistory(uid);
      expect(history, hasLength(1));
      expect(history.single.playerCount, 2);
      expect(await PendingScoreStore().load(uid), isEmpty);
      // Pass-and-play answers are not counted in a player's accuracy.
      expect((await AccuracyStore().load(uid)).isEmpty, isTrue);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  testWidgets(
    'friend challenge: play it, upload the queued score, then see who won',
    (tester) async {
      final uid = 'integration-fc-${DateTime.now().millisecondsSinceEpoch}';
      final owner = LocalPlayer(uid: uid, isGuest: false);
      addTearDown(() => _deleteTestData(uid));
      final db = FakeFirebaseFirestore();
      final challenge = db.doc('challenges/$uid');
      await challenge.set({
        'senderUid': 'friend',
        'recipientUid': uid,
        'category': _category,
        'difficulty': 'Easy',
        'questions': [for (final q in _cachedQuestions()) q.toSharedJson()],
        'createdAt': Timestamp.now(),
      });
      await challenge.collection('attempts').doc('friend').set({'points': 0});
      final model = ChallengeDetailsViewModel(
        id: uid,
        uid: uid,
        repository: ChallengeRepository(store: ChallengeStore(db)),
      );
      addTearDown(model.dispose);

      await _startRound(
        tester,
        owner,
        _settings,
        screen: ChallengeDetailsScreen(id: uid, uid: uid, viewModel: model),
      );
      await _pumpUntil(tester, find.text('Play challenge'));
      await tester.pump(const Duration(seconds: 1)); // The button is enabled.
      await _tapText(tester, find.text('Play challenge'));
      await _playRound(tester, 5);
      await _pumpUntil(tester, find.text('Saved to match history'));

      final queued = await PendingScoreStore().load(uid);
      expect(queued.single.challengeId, uid);
      await ScoreRepository(
        cloud: FirestoreScoreStore(db),
      ).upload(queued.single);
      expect(await PendingScoreStore().load(uid), isEmpty);

      await tester.pageBack();
      await _pumpUntil(tester, find.text('You won!'));
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
