import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quizlet/data/local/question_pack_store.dart';
import 'package:quizlet/view_models/question_packs_view_model.dart';
import 'package:quizlet/data/firebase/shared_question_pack_store.dart';
import 'package:quizlet/models/trivia_question.dart';
import 'package:quizlet/repositories/question_pack_repository.dart';

class MockQuestionPackStore extends Mock implements QuestionPackStore {}

class MockSharedQuestionPackStore extends Mock
    implements SharedQuestionPackStore {}

final questions = [
  for (var i = 0; i < 5; i++)
    TriviaQuestion(
      text: 'Capital $i?',
      answers: ['City $i', 'Town $i', 'Village $i', 'Port $i'],
      correctAnswer: 'City $i',
    ),
];

final capitals = QuestionPack(id: 1, title: 'Capitals', questions: questions);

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
    when(() => store.load('me', 2)).thenAnswer((_) async => null);
  });

  QuestionPacksViewModel model({bool canShare = true}) {
    final created = QuestionPacksViewModel(
      ownerUid: 'me',
      canShare: canShare,
      repository: QuestionPackRepository(store: store, shared: shared),
    );
    addTearDown(created.dispose);
    return created;
  }

  test('lists the player’s packs', () async {
    final packs = await model().packs;

    expect(packs.single.title, 'Capitals');
    expect(packs.single.questionCount, 5);
  });

  test('refresh loads the list again and notifies the screen', () async {
    final packs = model();
    await packs.packs;
    var notified = false;
    packs.addListener(() => notified = true);

    packs.refresh();
    await packs.packs;

    expect(notified, isTrue);
    verify(() => store.list('me')).called(2);
  });

  group('loadPack', () {
    test('returns the saved pack', () async {
      expect((await model().loadPack(1)).title, 'Capitals');
    });

    test('explains a pack that no longer exists', () async {
      await expectLater(model().loadPack(2), throwsA(isA<FormatException>()));
    });
  });

  group('run', () {
    test('is busy while the action runs', () async {
      final packs = model();
      bool? busyDuringAction;

      final error = await packs.run(() async {
        busyDuringAction = packs.busy;
      }, failureMessage: 'Failed');

      expect(error, isNull);
      expect(busyDuringAction, isTrue);
      expect(packs.busy, isFalse);
    });

    test('returns the message of a validation error', () async {
      final error = await model().run(
        () async => throw const FormatException('Bad pack'),
        failureMessage: 'Failed',
      );

      expect(error, 'Bad pack');
    });

    test('returns the message of an ArgumentError', () async {
      final error = await model().run(
        () async => throw ArgumentError('Enter a pack title.'),
        failureMessage: 'Failed',
      );

      expect(error, 'Enter a pack title.');
    });

    test('returns the general message for other errors', () async {
      final error = await model().run(
        () async => throw Exception('offline'),
        failureMessage: 'Failed',
      );

      expect(error, 'Failed');
    });

    test('does not start a second action while one runs', () async {
      final packs = model();
      var ran = 0;

      final first = packs.run(() async {
        ran++;
        await Future<void>.delayed(Duration.zero);
      }, failureMessage: 'Failed');
      final second = await packs.run(() async => ran++, failureMessage: 'x');
      await first;

      expect(second, isNull);
      expect(ran, 1);
    });
  });

  group('sharing', () {
    test('publishes the pack and returns its code', () async {
      when(
        () => shared.publish(any(), ownerUid: 'me', code: any(named: 'code')),
      ).thenAnswer((_) async => 'abcdefghij0123456789');

      expect((await model().publish(1)).code, 'abcdefghij0123456789');
      verify(() => shared.publish(capitals, ownerUid: 'me', code: any(named: 'code'))).called(1);
    });

    test('a pack shared offline is queued with its code', () async {
      when(
        () => shared.publish(
          any(),
          ownerUid: 'me',
          code: any(named: 'code'),
        ),
      ).thenAnswer((_) async => throw TimeoutException('offline'));
      when(() => store.queueShare(any(), 1)).thenAnswer((_) async {});

      final share = await model().publish(1);

      expect(share.online, isFalse);
      verify(() => store.queueShare(share.code, 1)).called(1);
    });

    test('guests cannot share or import', () async {
      final guest = model(canShare: false);

      await expectLater(guest.publish(1), throwsA(isA<FormatException>()));
      await expectLater(
        guest.importPack('abcdefghij0123456789'),
        throwsA(isA<FormatException>()),
      );
      verifyNever(() => shared.publish(any(), ownerUid: any(named: 'ownerUid'), code: any(named: 'code')));
    });

    test('importing saves a copy and refreshes the list', () async {
      when(
        () => shared.fetch('abcdefghij0123456789'),
      ).thenAnswer((_) async => (title: 'Imported', questions: questions));
      when(
        () => store.save(
          ownerUid: 'me',
          title: 'Imported',
          questions: questions,
        ),
      ).thenAnswer((_) async => 7);
      final packs = model();
      await packs.packs;

      await packs.importPack('abcdefghij0123456789');

      verify(
        () => store.save(ownerUid: 'me', title: 'Imported', questions: questions),
      ).called(1);
      verify(() => store.list('me')).called(2);
    });
  });
}
