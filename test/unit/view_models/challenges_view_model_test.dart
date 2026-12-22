import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quizlet/data/firebase/challenge_store.dart';
import 'package:quizlet/view_models/challenges_view_model.dart';
import 'package:quizlet/models/game_settings.dart';
import 'package:quizlet/data/api/trivia_api.dart';
import 'package:quizlet/models/trivia_question.dart';
import 'package:quizlet/repositories/trivia_repository.dart';
import 'package:quizlet/repositories/challenge_repository.dart';

import '../../helpers/fake_challenge_cache.dart';

class MockTriviaRepository extends Mock implements TriviaRepository {}

const me = 'meeeeeeeeeeeeeeeeeeeeeeeeee1';
const friend = 'friendddddddddddddddddddddd2';

const settings = GameSettings(
  category: 'Science',
  difficulty: 'Easy',
  questionCount: 5,
  playerNames: [],
);

final questions = [
  for (var i = 0; i < 5; i++)
    TriviaQuestion(
      text: 'Question $i?',
      answers: ['Right $i', 'Wrong $i a', 'Wrong $i b', 'Wrong $i c'],
      correctAnswer: 'Right $i',
    ),
];

FriendChallenge challenge(String id, String sender, String recipient) =>
    FriendChallenge(
      id: id,
      senderUid: sender,
      recipientUid: recipient,
      category: 'Science',
      difficulty: 'Easy',
      questions: const [],
      createdAt: null,
    );

void main() {
  late FakeFirebaseFirestore db;
  late MockTriviaRepository trivia;
  late ChallengesViewModel model;

  setUpAll(() => registerFallbackValue(settings));

  setUp(() {
    db = FakeFirebaseFirestore();
    trivia = MockTriviaRepository();
    model = ChallengesViewModel(
      me,
      repository: ChallengeRepository(
        store: ChallengeStore(db),
        cache: FakeChallengeCache(),
      ),
      trivia: trivia,
    );
    when(
      () => trivia.loadRound(any()),
    ).thenAnswer((_) async => (questions: questions, offline: false));
  });

  tearDown(() => model.dispose());

  group('tabs', () {
    final all = [
      challenge('received', friend, me),
      challenge('sent', me, friend),
    ];

    test('shows the received challenges first', () {
      expect(model.visible(all).map((c) => c.id), ['received']);
    });

    test('switches to the sent challenges', () {
      var notified = 0;
      model.addListener(() => notified++);

      model.selectSent(true);

      expect(model.visible(all).map((c) => c.id), ['sent']);
      expect(notified, 1);
    });
  });

  group('validateFriendCode', () {
    test('rejects your own code', () {
      expect(model.validateFriendCode(me), isNotNull);
    });

    test('rejects a code with the wrong format', () {
      expect(model.validateFriendCode('abc'), 'Enter a valid friend code.');
    });

    test('accepts a friend’s code', () {
      expect(model.validateFriendCode(friend), isNull);
    });
  });

  test('enableFriendCode lets friends find you', () async {
    expect(await model.enableFriendCode(), isTrue);

    expect((await db.doc('challenge_players/$me').get()).exists, isTrue);
    expect(model.busy, isFalse);
  });

  group('send', () {
    test('sends the loaded round and switches to the sent tab', () async {
      await ChallengeStore(db).enableFriendCode(friend);
      final busy = <bool>[];
      model.addListener(() => busy.add(model.busy));

      final message = await model.send(friend, settings);

      expect(message, 'Challenge sent.');
      expect(model.showSent, isTrue);
      expect(busy.first, isTrue);
      expect(model.busy, isFalse);
      expect((await db.collection('challenges').get()).docs, hasLength(1));
    });

    test('explains when the friend code is unknown', () async {
      final message = await model.send(friend, settings);

      expect(message, contains('No player found'));
      expect(model.showSent, isFalse);
    });

    test('shows the API message when questions cannot load', () async {
      when(
        () => trivia.loadRound(any()),
      ).thenThrow(const TriviaException('Too few questions'));

      expect(await model.send(friend, settings), 'Too few questions');
    });
  });
}
