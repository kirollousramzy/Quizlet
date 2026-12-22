import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quizlet/view_models/game_setup_view_model.dart';
import 'package:quizlet/data/api/trivia_api.dart';
import 'package:quizlet/repositories/trivia_repository.dart';

class MockTriviaRepository extends Mock implements TriviaRepository {}

const apiCategories = {9: 'General Knowledge', 17: 'Science & Nature'};

void main() {
  late MockTriviaRepository trivia;
  late GameSetupViewModel model;

  setUp(() {
    trivia = MockTriviaRepository();
    model = GameSetupViewModel(trivia: trivia);
  });

  tearDown(() => model.dispose());

  group('loadCategories', () {
    test('shows the categories from the API', () async {
      when(
        () => trivia.loadCategories(),
      ).thenAnswer((_) async => (categories: apiCategories, offline: false));

      await model.loadCategories();

      expect(model.categories, apiCategories);
      expect(model.categoryChoices, [GameSetupViewModel.anyCategory, 9, 17]);
      expect(model.loadingCategories, isFalse);
      expect(model.savedCategories, isFalse);
      expect(model.categoryLoadFailed, isFalse);
    });

    test('marks categories that came from the offline cache', () async {
      when(
        () => trivia.loadCategories(),
      ).thenAnswer((_) async => (categories: apiCategories, offline: true));

      await model.loadCategories();

      expect(model.savedCategories, isTrue);
    });

    test('keeps the basic categories when loading fails', () async {
      when(
        () => trivia.loadCategories(),
      ).thenThrow(const TriviaException('Offline'));

      await model.loadCategories();

      expect(model.categoryLoadFailed, isTrue);
      expect(model.categories, TriviaApi.basicCategories);
      expect(model.loadingCategories, isFalse);
    });

    test('resets a chosen category that no longer exists', () async {
      when(
        () => trivia.loadCategories(),
      ).thenAnswer((_) async => (categories: apiCategories, offline: false));
      model.selectCategory(999);

      await model.loadCategories();

      expect(model.categoryId, GameSetupViewModel.anyCategory);
    });
  });

  group('validateName', () {
    test('requires a name', () {
      expect(model.validateName('  ', ['', '']), 'Enter a player name');
    });

    test('rejects the same name twice, ignoring case and spaces', () {
      expect(
        model.validateName('Ana', ['Ana', ' ana ']),
        'Use a different name',
      );
    });

    test('ignores the hidden fields of players not playing', () {
      model.selectPlayerCount(2);

      expect(model.validateName('Ana', ['Ana', 'Bob', 'Ana', '']), isNull);
    });
  });

  group('buildSettings', () {
    test('a solo round has no player names', () {
      final settings = model.buildSettings(['Ana', 'Bob', '', '']);

      expect(settings.playerNames, isEmpty);
      expect(settings.questionCount, 10);
      expect(settings.categoryId, isNull);
      expect(settings.category, 'Any category');
    });

    test('pass-and-play keeps the trimmed names of the chosen players', () {
      model
        ..selectPassAndPlay(true)
        ..selectPlayerCount(3)
        ..selectQuestionCount(30)
        ..selectDifficulty('Hard');

      final settings = model.buildSettings([' Ana ', 'Bob', 'Cy', 'Dee']);

      expect(settings.playerNames, ['Ana', 'Bob', 'Cy']);
      expect(settings.questionCount, 30);
      expect(settings.difficulty, 'Hard');
    });

    test('uses the chosen category id and name', () async {
      when(
        () => trivia.loadCategories(),
      ).thenAnswer((_) async => (categories: apiCategories, offline: false));
      await model.loadCategories();
      model.selectCategory(17);

      final settings = model.buildSettings(const []);

      expect(settings.categoryId, 17);
      expect(settings.category, 'Science & Nature');
    });
  });

  test('offers 5 to 50 questions and 2 to 4 players', () {
    expect(GameSetupViewModel.questionCounts.first, 5);
    expect(GameSetupViewModel.questionCounts.last, 50);
    expect(GameSetupViewModel.playerCounts, [2, 3, 4]);
  });

  test('pass-and-play gives every player the same number of turns', () {
    model
      ..selectQuestionCount(5)
      ..selectPassAndPlay(true);
    expect(model.questionCount, 10);

    model.selectPlayerCount(3);
    expect(model.questionCount, 15);
    expect(model.questionChoices, [15, 30, 45]);

    model
      ..selectQuestionCount(45)
      ..selectPlayerCount(4);
    expect(model.questionCount, 40);
  });

  test('notifies the screen when a choice changes', () {
    var notified = 0;
    model.addListener(() => notified++);

    model.selectDifficulty('Easy');
    model.selectPassAndPlay(true);

    expect(notified, 2);
  });

  test('starts in pass-and-play when asked', () {
    final passAndPlay = GameSetupViewModel(
      trivia: trivia,
      initialPassAndPlay: true,
    );
    addTearDown(passAndPlay.dispose);

    expect(passAndPlay.passAndPlay, isTrue);
  });
}
