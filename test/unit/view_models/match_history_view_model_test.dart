import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quizlet/data/local/match_history_store.dart';
import 'package:quizlet/view_models/match_history_view_model.dart';
import 'package:quizlet/models/match_result.dart';
import 'package:quizlet/repositories/match_repository.dart';

class MockMatchHistoryStore extends Mock implements MatchHistoryStore {}

MatchSummary summary({
  String id = 'm1',
  int players = 1,
  bool isSample = false,
}) => MatchSummary(
  id: id,
  playedAt: DateTime(2026, 12, 16, 15),
  category: 'Science',
  playerCount: players,
  score: 42,
  isSample: isSample,
);

final match = MatchResult(
  id: 'm1',
  playedAt: DateTime(2026, 12, 16, 15),
  category: 'Science',
  difficulty: 'Easy',
  isSample: false,
  players: const [MatchPlayer(name: 'You', score: 42)],
  answers: const [],
);

void main() {
  late MockMatchHistoryStore store;

  setUp(() {
    store = MockMatchHistoryStore();
    when(() => store.loadHistory('me')).thenAnswer((_) async => [summary()]);
    when(() => store.loadMatch('me', 'm1')).thenAnswer((_) async => match);
  });

  MatchHistoryViewModel model() {
    final created = MatchHistoryViewModel(ownerUid: 'me',
      repository: MatchRepository(history: store),
    );
    addTearDown(created.dispose);
    return created;
  }

  test('loads the player’s saved matches', () async {
    expect((await model().matches).single.id, 'm1');
  });

  test('refresh loads the list again', () async {
    final history = model();
    await history.matches;

    history.refresh();
    await history.matches;

    verify(() => store.loadHistory('me')).called(2);
  });

  group('labels', () {
    test('a sample round is named as such', () {
      expect(MatchHistoryViewModel.titleOf(summary(isSample: true)), 'Sample round');
      expect(MatchHistoryViewModel.titleOf(summary()), 'Science');
    });

    test('shows solo or the number of players', () {
      expect(MatchHistoryViewModel.playersOf(summary()), 'Solo');
      expect(MatchHistoryViewModel.playersOf(summary(players: 3)), '3 players');
    });
  });

  group('open', () {
    test('loads the full match and marks it while opening', () async {
      final history = model();
      final opening = <String?>[];
      history.addListener(() => opening.add(history.openingId));

      final result = await history.open(summary());

      expect(result, same(match));
      expect(opening, ['m1', null]);
    });

    test('ignores a second tap while a match is opening', () async {
      final slow = Completer<MatchResult>();
      when(() => store.loadMatch('me', 'm1')).thenAnswer((_) => slow.future);
      final history = model();

      final first = history.open(summary());
      final second = await history.open(summary(id: 'm2'));
      slow.complete(match);

      expect(second, isNull);
      expect(await first, same(match));
      verifyNever(() => store.loadMatch('me', 'm2'));
    });

    test('can open another match after a failure', () async {
      when(
        () => store.loadMatch('me', 'm1'),
      ).thenAnswer((_) async => throw StateError('missing'));
      final history = model();

      await expectLater(history.open(summary()), throwsA(isA<StateError>()));

      expect(history.openingId, isNull);
    });
  });
}
