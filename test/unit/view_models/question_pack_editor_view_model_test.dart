import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quizlet/view_models/question_pack_editor_view_model.dart';
import 'package:quizlet/data/local/question_pack_store.dart';
import 'package:quizlet/models/trivia_question.dart';
import 'package:quizlet/repositories/question_pack_repository.dart';

class MockQuestionPackStore extends Mock implements QuestionPackStore {}

TriviaQuestion question(int i) => TriviaQuestion(
  text: 'Capital $i?',
  answers: ['City $i', 'Town $i', 'Village $i', 'Port $i'],
  correctAnswer: 'City $i',
);

void main() {
  late MockQuestionPackStore store;

  setUpAll(() => registerFallbackValue(<TriviaQuestion>[]));

  setUp(() {
    store = MockQuestionPackStore();
    when(
      () => store.save(
        ownerUid: any(named: 'ownerUid'),
        title: any(named: 'title'),
        questions: any(named: 'questions'),
        packId: any(named: 'packId'),
      ),
    ).thenAnswer((_) async => 1);
  });

  QuestionPackEditorViewModel model({QuestionPack? pack}) {
    final created = QuestionPackEditorViewModel(
      ownerUid: 'me',
      pack: pack,
      repository: QuestionPackRepository(store: store),
    );
    addTearDown(created.dispose);
    return created;
  }

  QuestionPackEditorViewModel withQuestions(int count) {
    final editor = model();
    for (var i = 0; i < count; i++) {
      editor.putQuestion(question(i));
    }
    return editor;
  }

  test('a new pack starts empty', () {
    final editor = model();

    expect(editor.isNew, isTrue);
    expect(editor.questions, isEmpty);
    expect(editor.countLabel, 'Questions (0/50)');
  });

  test('editing a pack starts with a copy of its questions', () {
    final pack = QuestionPack(id: 3, title: 'Capitals', questions: [question(0)]);
    final editor = model(pack: pack);

    editor.putQuestion(question(1));

    expect(editor.isNew, isFalse);
    expect(editor.questions, hasLength(2));
    expect(pack.questions, hasLength(1));
  });

  test('adds, replaces and removes questions', () {
    final editor = withQuestions(2);

    editor.putQuestion(question(9), index: 0);
    expect(editor.questions.first.text, 'Capital 9?');

    editor.removeQuestion(1);
    expect(editor.questions.map((q) => q.text), ['Capital 9?']);
  });

  test('stops at 50 questions', () {
    final editor = withQuestions(50);

    expect(editor.canAddMore, isFalse);
    editor.putQuestion(question(51));
    expect(editor.questions, hasLength(50));
  });

  test('validateTitle requires a title', () {
    expect(QuestionPackEditorViewModel.validateTitle('  '), isNotNull);
    expect(QuestionPackEditorViewModel.validateTitle('Capitals'), isNull);
  });

  group('save', () {
    test('needs at least 5 questions', () async {
      final editor = withQuestions(4);

      expect(await editor.save('Capitals'), isFalse);
      expect(editor.error, 'Add at least 5 questions.');
      verifyNever(
        () => store.save(
          ownerUid: any(named: 'ownerUid'),
          title: any(named: 'title'),
          questions: any(named: 'questions'),
        ),
      );
    });

    test('saves a new pack', () async {
      final editor = withQuestions(5);

      expect(await editor.save('Capitals'), isTrue);
      verify(
        () => store.save(
          ownerUid: 'me',
          title: 'Capitals',
          questions: editor.questions,
          packId: null,
        ),
      ).called(1);
      expect(editor.saving, isFalse);
    });

    test('updates an existing pack', () async {
      final editor = model(
        pack: QuestionPack(
          id: 3,
          title: 'Capitals',
          questions: [for (var i = 0; i < 5; i++) question(i)],
        ),
      );

      await editor.save('Capitals 2');

      verify(
        () => store.save(
          ownerUid: 'me',
          title: 'Capitals 2',
          questions: any(named: 'questions'),
          packId: 3,
        ),
      ).called(1);
    });

    test('shows the store’s validation message', () async {
      when(
        () => store.save(
          ownerUid: any(named: 'ownerUid'),
          title: any(named: 'title'),
          questions: any(named: 'questions'),
          packId: any(named: 'packId'),
        ),
      ).thenThrow(ArgumentError('Question 2 needs four different answers.'));
      final editor = withQuestions(5);

      expect(await editor.save('Capitals'), isFalse);
      expect(editor.error, 'Question 2 needs four different answers.');
    });

    test('shows a general message when saving fails', () async {
      when(
        () => store.save(
          ownerUid: any(named: 'ownerUid'),
          title: any(named: 'title'),
          questions: any(named: 'questions'),
          packId: any(named: 'packId'),
        ),
      ).thenThrow(StateError('disk full'));
      final editor = withQuestions(5);

      expect(await editor.save('Capitals'), isFalse);
      expect(editor.error, 'Could not save the pack. Try again.');
      expect(editor.saving, isFalse);
    });
  });
}
