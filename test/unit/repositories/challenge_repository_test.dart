import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizlet/data/firebase/challenge_store.dart';
import 'package:quizlet/data/local/sample_questions.dart';
import 'package:quizlet/models/game_settings.dart';
import 'package:quizlet/models/trivia_question.dart';
import 'package:quizlet/repositories/challenge_repository.dart';

import '../../helpers/fake_challenge_cache.dart';

class OfflineStore extends ChallengeStore {
  OfflineStore(super.db);

  @override
  Future<void> send({
    String? id,
    required String senderUid,
    required String recipientUid,
    required GameSettings settings,
    required List<TriviaQuestion> questions,
  }) async => throw FirebaseException(plugin: 'test', code: 'unavailable');
}

const me = 'meeeeeeeeeeeeeeeeeeeeeeeeee1';
const friend = 'friendddddddddddddddddddddd2';

void main() {
  late FakeFirebaseFirestore db;
  late FakeChallengeCache cache;

  setUp(() async {
    db = FakeFirebaseFirestore();
    cache = FakeChallengeCache();
    // Sent without a connection.
    final sent = await ChallengeRepository(
      store: OfflineStore(db),
      cache: cache,
    ).send(
      senderUid: me,
      recipientUid: friend,
      settings: const GameSettings(
        category: 'Science',
        difficulty: 'Easy',
        questionCount: 5,
        playerNames: [],
      ),
      questions: sampleQuestions,
    );
    expect(sent, isFalse);
    expect(cache.statuses.values, [ChallengeStatus.waiting]);
  });

  ChallengeRepository online() =>
      ChallengeRepository(store: ChallengeStore(db), cache: cache);

  test('a challenge sent offline is uploaded later with the same id', () async {
    await online().enableFriendCode(friend);

    await online().uploadQueued(me);

    final saved = (await db.collection('challenges').get()).docs.single;
    expect(saved.id, cache.rows.keys.single);
    expect(cache.statuses.values, [ChallengeStatus.sent]);
  });

  test('an unknown friend code stops the upload', () async {
    await online().uploadQueued(me);

    expect((await db.collection('challenges').get()).docs, isEmpty);
    expect(cache.statuses.values, [ChallengeStatus.rejected]);
  });

  test('questions are read from the phone', () async {
    final loaded = await online().loadQuestions(cache.rows.keys.single);

    expect(loaded.map((q) => q.text), sampleQuestions.map((q) => q.text));
  });
}
