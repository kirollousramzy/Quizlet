import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:quizlet/data/local/player_store.dart';
import 'package:quizlet/data/local/quiz_database.dart';
import 'package:quizlet/data/local/trivia_cache.dart';
import 'package:quizlet/models/game_settings.dart';
import 'package:quizlet/models/trivia_question.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // New names each run, because the database stays on the device.
  final id = 'offline-${DateTime.now().millisecondsSinceEpoch}';

  tearDownAll(() async {
    final db = await QuizDatabase.open();
    await db.delete('cached_questions', where: 'category = ?', whereArgs: [id]);
    await db.delete('categories', where: 'name = ?', whereArgs: [id]);
    await db.delete('players', where: 'uid = ?', whereArgs: [id]);
  });

  testWidgets('offline questions repeat only after the whole category', (
    _,
  ) async {
    final cache = TriviaCache();
    await cache.saveQuestions([
      for (var i = 0; i < 10; i++)
        TriviaQuestion(
          text: '$id question $i?',
          answers: const ['A', 'B', 'C', 'D'],
          correctAnswer: 'A',
          category: id,
          difficulty: 'easy',
        ),
    ]);
    final settings = GameSettings(
      category: id,
      difficulty: 'Any difficulty',
      questionCount: 5,
      playerNames: const [],
    );

    final shown = <String>[];
    for (var round = 0; round < 3; round++) {
      final questions = await cache.loadQuestions(settings);
      expect(questions, hasLength(5));
      for (final question in questions) {
        await cache.markShown(question);
        shown.add(question.text);
      }
    }

    expect(shown.take(10).toSet(), hasLength(10));
  });

  testWidgets('a nickname chosen offline stays queued on the phone', (_) async {
    final store = PlayerStore();
    await store.save(LocalPlayer(uid: id, isGuest: false));

    await store.setNickname(id, 'Champion', queued: true);
    expect(await store.queuedNickname(id), 'Champion');
    expect((await store.load(id))?.displayName, 'Champion');

    await store.setNickname(id, 'Champion');
    expect(await store.queuedNickname(id), isNull);
  });
}
