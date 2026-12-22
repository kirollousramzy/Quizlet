import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quizlet/view_models/daily_challenge_view_model.dart';
import 'package:quizlet/data/local/daily_progress.dart';
import 'package:quizlet/data/api/trivia_api.dart';
import 'package:quizlet/repositories/match_repository.dart';

class MockDailyProgressStore extends Mock implements DailyProgressStore {}

void main() {
  late MockDailyProgressStore store;
  final today = DateTime(2026, 12, 16, 20);

  setUp(() {
    store = MockDailyProgressStore();
    when(
      () => store.load('me'),
    ).thenAnswer((_) async => const DailyProgress('2026-12-15', 4));
  });

  DailyChallengeViewModel model() {
    final created = DailyChallengeViewModel(
      uid: 'me',
      repository: MatchRepository(daily: store),
      clock: () => today,
    );
    addTearDown(created.dispose);
    return created;
  }

  group('categoryFor', () {
    test('is the same all day', () {
      expect(
        DailyChallengeViewModel.categoryFor(DateTime(2026, 12, 16, 0, 5)),
        isA<MapEntry<int, String>>().having(
          (entry) => entry.key,
          'key',
          DailyChallengeViewModel.categoryFor(DateTime(2026, 12, 16, 23)).key,
        ),
      );
    });

    test('changes from one day to the next', () {
      final monday = DailyChallengeViewModel.categoryFor(DateTime(2026, 12, 14));
      final tuesday = DailyChallengeViewModel.categoryFor(
        DateTime(2026, 12, 15),
      );
      expect(monday.key, isNot(tuesday.key));
    });

    test('is one of the basic categories', () {
      final category = DailyChallengeViewModel.categoryFor(today);
      expect(TriviaApi.basicCategories[category.key], category.value);
    });
  });

  test('the round has 10 questions in today’s category', () {
    final daily = model();

    final settings = daily.settings;

    expect(settings.questionCount, 10);
    expect(settings.category, daily.category.value);
    expect(settings.categoryId, daily.category.key);
    expect(settings.playerNames, isEmpty);
  });

  test('knows whether today was played', () async {
    final daily = model();

    expect(daily.playedToday(await daily.progress), isFalse);
    expect(daily.playedToday(const DailyProgress('2026-12-16', 5)), isTrue);
  });

  test('refresh loads the progress again and updates the screen', () async {
    final daily = model();
    await daily.progress;
    var notified = false;
    daily.addListener(() => notified = true);

    daily.refresh();
    await daily.progress;

    expect(notified, isTrue);
    verify(() => store.load('me')).called(2);
  });
}
