import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/firebase/firestore_score_store.dart';
import '../data/local/pending_score_store.dart';

/// The SQLite queue of scores and their upload to Firestore.
class ScoreRepository {
  /// [queue] and [cloud] can be replaced in tests.
  ScoreRepository({PendingScoreStore? queue, FirestoreScoreStore? cloud})
    : _queue = queue ?? PendingScoreStore(),
      _injectedCloud = cloud;

  final PendingScoreStore _queue;
  final FirestoreScoreStore? _injectedCloud;
  late final _cloud =
      _injectedCloud ?? FirestoreScoreStore(FirebaseFirestore.instance);

  Future<List<PendingScore>> pending(String uid) => _queue.load(uid);

  /// Uploads [score], then removes it from the queue.
  Future<void> upload(PendingScore score) async {
    await _cloud.upload(score).timeout(const Duration(seconds: 15));
    await _queue.remove(score);
  }
}
