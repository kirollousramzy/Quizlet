import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quizlet/view_models/challenge_details_view_model.dart';
import 'package:quizlet/data/firebase/challenge_store.dart';
import 'package:quizlet/data/local/pending_score_store.dart';
import 'package:quizlet/models/trivia_question.dart';
import 'package:quizlet/repositories/challenge_repository.dart';

import '../../helpers/fake_challenge_cache.dart';

class MockPendingScoreStore extends Mock implements PendingScoreStore {}

const me = 'meeeeeeeeeeeeeeeeeeeeeeeeee1';
const friend = 'friendddddddddddddddddddddd2';

PendingScore queued(String? challengeId) => PendingScore(
  matchId: 'm1',
  ownerUid: me,
  points: 40,
  completedAt: DateTime.utc(2026, 12, 16),
  challengeId: challengeId,
);

const sent = FriendChallenge(
  id: 'c1',
  senderUid: me,
  recipientUid: friend,
  category: 'Science',
  difficulty: 'Easy',
  questions: [],
  createdAt: null,
);

void main() {
  late FakeFirebaseFirestore db;
  late MockPendingScoreStore pending;

  setUp(() {
    db = FakeFirebaseFirestore();
    pending = MockPendingScoreStore();
    when(() => pending.load(me)).thenAnswer((_) async => []);
  });

  ChallengeDetailsViewModel model({String uid = me}) {
    final created = ChallengeDetailsViewModel(
      id: 'c1',
      uid: uid,
      repository: ChallengeRepository(
        store: ChallengeStore(db),
        cache: FakeChallengeCache(),
        scores: pending,
      ),
    );
    addTearDown(created.dispose);
    return created;
  }

  group('pending', () {
    test('is false when no attempt is waiting to sync', () async {
      expect(await model().pending, isFalse);
    });

    test('is true when this challenge’s score is queued', () async {
      when(() => pending.load(me)).thenAnswer((_) async => [queued('c1')]);

      expect(await model().pending, isTrue);
    });

    test('ignores queued scores of other rounds', () async {
      when(
        () => pending.load(me),
      ).thenAnswer((_) async => [queued(null), queued('c2')]);

      expect(await model().pending, isFalse);
    });

    test('is checked again when the player comes back from the round', () async {
      final details = model();
      await details.pending;

      details.setPlaying(true);
      expect(details.playing, isTrue);
      details.setPlaying(false);
      await details.pending;

      expect(details.playing, isFalse);
      verify(() => pending.load(me)).called(2);
    });
  });

  group('scoresFor', () {
    test('finds your score and your friend’s as the sender', () {
      final scores = model().scoresFor(sent, {me: 40, friend: 55});

      expect(scores.yours, 40);
      expect(scores.theirs, 55);
    });

    test('works the same for the recipient', () {
      when(() => pending.load(friend)).thenAnswer((_) async => []);
      final scores = model(uid: friend).scoresFor(sent, {me: 40});

      expect(scores.yours, isNull);
      expect(scores.theirs, 40);
    });
  });

  test('outcome compares both scores', () {
    final details = model();

    expect(details.outcome(50, 40), 'You won!');
    expect(details.outcome(40, 50), 'Your friend won.');
    expect(details.outcome(40, 40), 'Tie');
  });

  test('loads the challenge, its scores and its questions', () async {
    await db.doc('challenges/c1').set({
      'senderUid': me,
      'recipientUid': friend,
      'category': 'Science',
      'difficulty': 'Easy',
      'questions': [
        for (var i = 0; i < 5; i++)
          TriviaQuestion(
            text: 'Q$i?',
            answers: ['A$i', 'B$i', 'C$i', 'D$i'],
            correctAnswer: 'A$i',
          ).toSharedJson(),
      ],
      'createdAt': Timestamp.fromDate(DateTime(2026, 12, 16)),
    });
    await db.doc('challenges/c1/attempts/$friend').set({'points': 55});
    final details = model();

    expect((await details.challenge.first)?.category, 'Science');
    expect(await details.scores.first, {friend: 55});
    expect(await details.loadQuestions(), hasLength(5));
  });
}
