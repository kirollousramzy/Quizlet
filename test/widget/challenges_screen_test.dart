import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quizlet/data/firebase/challenge_store.dart';
import 'package:quizlet/views/screens/challenges_screen.dart';
import 'package:quizlet/view_models/challenges_view_model.dart';
import 'package:quizlet/models/trivia_question.dart';
import 'package:quizlet/repositories/trivia_repository.dart';
import 'package:quizlet/repositories/challenge_repository.dart';

import '../helpers/fake_challenge_cache.dart';
import '../helpers/question_harness.dart';

class MockTriviaRepository extends Mock implements TriviaRepository {}

const me = 'meeeeeeeeeeeeeeeeeeeeeeeeee1';
const friend = 'friendddddddddddddddddddddd2';

void main() {
  late FakeFirebaseFirestore db;
  late ChallengesViewModel model;

  setUp(() {
    db = FakeFirebaseFirestore();
    model = ChallengesViewModel(
      me,
      repository: ChallengeRepository(
        store: ChallengeStore(db),
        cache: FakeChallengeCache(),
      ),
      trivia: MockTriviaRepository(),
    );
  });

  tearDown(() => model.dispose());

  Future<void> addChallenge(
    String id,
    String sender,
    String recipient,
    String category,
  ) => db.doc('challenges/$id').set({
    'senderUid': sender,
    'recipientUid': recipient,
    'category': category,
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

  Future<void> pumpScreen(WidgetTester tester) async {
    setScreenSize(tester, const Size(500, 1000));
    await tester.pumpWidget(
      MaterialApp(home: ChallengesScreen(uid: me, viewModel: model)),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
  }

  testWidgets('says when no challenges were received', (tester) async {
    await pumpScreen(tester);

    expect(find.text('No challenges received yet.'), findsOneWidget);
    expect(find.text('New challenge'), findsOneWidget);
    expect(find.text('Copy my friend code'), findsOneWidget);
  });

  testWidgets('lists received challenges and switches to sent ones', (
    tester,
  ) async {
    await addChallenge('r1', friend, me, 'History');
    await addChallenge('s1', me, friend, 'Science');
    await pumpScreen(tester);

    expect(find.text('History'), findsOneWidget);
    expect(find.text('5 questions · Easy'), findsOneWidget);
    expect(find.text('Science'), findsNothing);

    await tester.tap(find.text('Sent'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Science'), findsOneWidget);
    expect(find.text('History'), findsNothing);
  });

  testWidgets('checks the friend code before continuing', (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.text('New challenge'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(TextFormField), 'abc');
    await tester.tap(find.text('Continue'));
    await tester.pump();

    expect(find.text('Enter a valid friend code.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), me);
    await tester.tap(find.text('Continue'));
    await tester.pump();

    expect(find.text('Enter your friend’s code.'), findsOneWidget);
  });
}
