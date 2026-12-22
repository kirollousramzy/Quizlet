import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quizlet/data/firebase/firestore_score_store.dart';
import 'package:quizlet/data/local/pending_score_store.dart';
import 'package:quizlet/view_models/score_sync_controller.dart';
import 'package:quizlet/repositories/score_repository.dart';

import '../../helpers/settle.dart';

class MockPendingScoreStore extends Mock implements PendingScoreStore {}

class MockFirestoreScoreStore extends Mock implements FirestoreScoreStore {}

final score = PendingScore(
  matchId: 'm1',
  ownerUid: 'me',
  points: 40,
  completedAt: DateTime.utc(2026, 12, 16),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MockPendingScoreStore queue;
  late MockFirestoreScoreStore cloud;

  setUpAll(() => registerFallbackValue(score));

  setUp(() {
    queue = MockPendingScoreStore();
    cloud = MockFirestoreScoreStore();
    when(() => queue.load('me')).thenAnswer((_) async => [score]);
    when(() => queue.remove(any())).thenAnswer((_) async {});
    when(() => cloud.upload(any())).thenAnswer((_) async {});
  });

  Future<ScoreSyncController> signIn({Future<void> Function()? profile}) async {
    final sync = ScoreSyncController(
      uploadChanges: profile,
      repository: ScoreRepository(queue: queue, cloud: cloud),
    );
    addTearDown(sync.dispose);
    sync.setOwner('me');
    await settle();
    return sync;
  }

  test('uploads the queued scores and empties the queue', () async {
    final sync = await signIn();

    verify(() => queue.remove(score)).called(1);
    expect(sync.pendingCount, 0);
    expect(sync.hasFailed, isFalse);
  });

  test('keeps a score that failed and uploads it on the retry', () async {
    when(
      () => cloud.upload(any()),
    ).thenAnswer((_) async => throw Exception('offline'));
    final sync = await signIn();

    expect(sync.hasFailed, isTrue);
    expect(sync.pendingCount, 1);
    verifyNever(() => queue.remove(any()));

    when(() => cloud.upload(any())).thenAnswer((_) async {});
    await sync.sync();

    expect(sync.hasFailed, isFalse);
    verify(() => queue.remove(score)).called(1);
  });

  test('a failed nickname upload does not block the scores', () async {
    final sync = await signIn(profile: () async => throw Exception('offline'));

    expect(sync.hasFailed, isTrue);
    verify(() => queue.remove(score)).called(1);
  });
}
