import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quizlet/data/local/question_pack_store.dart';
import 'package:quizlet/views/screens/question_packs_screen.dart';
import 'package:quizlet/view_models/question_packs_view_model.dart';
import 'package:quizlet/data/firebase/shared_question_pack_store.dart';
import 'package:quizlet/models/trivia_question.dart';
import 'package:quizlet/repositories/question_pack_repository.dart';

import '../helpers/question_harness.dart';

class MockQuestionPackStore extends Mock implements QuestionPackStore {}

class MockSharedQuestionPackStore extends Mock
    implements SharedQuestionPackStore {}

final capitals = QuestionPack(
  id: 1,
  title: 'Capitals',
  questions: [
    for (var i = 0; i < 5; i++)
      TriviaQuestion(
        text: 'Capital $i?',
        answers: ['City $i', 'Town $i', 'Village $i', 'Port $i'],
        correctAnswer: 'City $i',
      ),
  ],
);

void main() {
  late MockQuestionPackStore store;
  late MockSharedQuestionPackStore shared;

  setUpAll(() => registerFallbackValue(capitals));

  setUp(() {
    store = MockQuestionPackStore();
    shared = MockSharedQuestionPackStore();
    when(() => shared.newCode()).thenReturn('abcdefghij0123456789');
    when(() => store.list('me')).thenAnswer(
      (_) async => [(id: 1, title: 'Capitals', questionCount: 5)],
    );
    when(() => store.load('me', 1)).thenAnswer((_) async => capitals);
  });

  Future<void> pumpScreen(WidgetTester tester, {bool canShare = true}) async {
    final model = QuestionPacksViewModel(
      ownerUid: 'me',
      canShare: canShare,
      repository: QuestionPackRepository(store: store, shared: shared),
    );
    addTearDown(model.dispose);
    setScreenSize(tester, const Size(500, 1000));
    await tester.pumpWidget(
      MaterialApp(
        home: QuestionPacksScreen(
          ownerUid: 'me',
          canShare: canShare,
          viewModel: model,
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('says when there are no packs yet', (tester) async {
    when(() => store.list('me')).thenAnswer((_) async => []);

    await pumpScreen(tester);

    expect(find.text('No packs yet.'), findsOneWidget);
    expect(find.text('New pack'), findsOneWidget);
    expect(find.text('Import pack'), findsOneWidget);
  });

  testWidgets('lists each pack with play, edit and share', (tester) async {
    await pumpScreen(tester);

    expect(find.text('Capitals'), findsOneWidget);
    expect(find.text('5 questions'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
  });

  testWidgets('offers a retry when the packs cannot load', (tester) async {
    when(
      () => store.list('me'),
    ).thenAnswer((_) async => throw StateError('locked'));

    await pumpScreen(tester);

    expect(find.text('Could not load your packs.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('shows the share code of a published pack', (tester) async {
    when(
      () => shared.publish(any(), ownerUid: 'me', code: any(named: 'code')),
    ).thenAnswer((_) async => 'abcdefghij0123456789');
    await pumpScreen(tester);

    await tester.tap(find.text('Share'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Share pack'), findsOneWidget);
    expect(find.text('abcdefghij0123456789'), findsOneWidget);
  });

  testWidgets('a guest is asked to sign in to share', (tester) async {
    await pumpScreen(tester, canShare: false);

    await tester.tap(find.text('Share'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Sign in with an account to share packs.'), findsOneWidget);
    verifyNever(() => shared.publish(any(), ownerUid: any(named: 'ownerUid'), code: any(named: 'code')));
  });

  testWidgets('checks the pack code before importing', (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.text('Import pack'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(TextFormField), 'short');
    await tester.tap(find.text('Import'));
    await tester.pump();

    expect(find.text('Enter the 20-character pack code.'), findsOneWidget);
    verifyNever(() => shared.fetch(any()));
  });
}
