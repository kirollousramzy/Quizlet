import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/firebase/challenge_store.dart';
import '../data/firebase/offline.dart';
import '../data/local/challenge_cache.dart';
import '../data/local/pending_score_store.dart';
import '../models/game_settings.dart';
import '../models/trivia_question.dart';

/// Friend challenges from Firestore, saved in SQLite for offline use.
class ChallengeRepository {
  /// [store], [cache] and [scores] can be replaced in tests.
  ChallengeRepository({
    ChallengeStore? store,
    ChallengeCache? cache,
    PendingScoreStore? scores,
  }) : _injectedStore = store,
       _cache = cache ?? ChallengeCache(),
       _scores = scores ?? PendingScoreStore();

  final ChallengeStore? _injectedStore;
  final ChallengeCache _cache;
  final PendingScoreStore _scores;
  late final _store =
      _injectedStore ?? ChallengeStore(FirebaseFirestore.instance);

  static bool isFriendCode(String value) => ChallengeStore.isFriendCode(value);

  Future<void> enableFriendCode(String uid) => _store.enableFriendCode(uid);

  Stream<Map<String, int>> watchScores(String id) => _store.watchScores(id);

  /// Shows the saved challenges first, then the online ones.
  Stream<List<FriendChallenge>> watchInbox(String uid) async* {
    final saved = await _cache.load(uid);
    if (saved.isNotEmpty) yield saved;
    await for (final online in _store.watchInbox(uid)) {
      await _cache.save(online);
      yield await _cache.load(uid);
    }
  }

  Stream<FriendChallenge?> watchChallenge(String id) async* {
    final saved = await _cache.find(id);
    if (saved != null) yield saved;
    await for (final online in _store.watchChallenge(id)) {
      if (online != null) await _cache.save([online]);
      yield online ?? saved;
    }
  }

  /// A challenge never changes, so the saved question set is used first.
  Future<List<TriviaQuestion>> loadQuestions(String id) async =>
      (await _cache.find(id))?.readQuestions() ?? await _store.loadQuestions(id);

  /// Whether the player's score for challenge [id] still has to upload.
  Future<bool> hasPendingScore(String uid, String id) async =>
      (await _scores.load(uid)).any((score) => score.challengeId == id);

  /// Sends a challenge. Without a connection it is queued instead, and this
  /// returns false.
  Future<bool> send({
    required String senderUid,
    required String recipientUid,
    required GameSettings settings,
    required List<TriviaQuestion> questions,
  }) async {
    final challenge = FriendChallenge(
      id: _store.newId(),
      senderUid: senderUid,
      recipientUid: recipientUid,
      category: settings.category,
      difficulty: settings.difficulty,
      questions: [for (final question in questions) question.toSharedJson()],
      createdAt: DateTime.now(),
      status: ChallengeStatus.waiting,
    );
    try {
      await _upload(challenge, settings);
      return true;
    } catch (error) {
      if (!isOffline(error)) rethrow;
      await _cache.save([challenge]);
      return false;
    }
  }

  /// Uploads the challenges [uid] sent offline.
  Future<void> uploadQueued(String uid) async {
    for (final challenge in await _cache.load(uid)) {
      if (challenge.senderUid != uid ||
          challenge.status != ChallengeStatus.waiting) {
        continue;
      }
      var status = ChallengeStatus.sent;
      try {
        await _upload(challenge, challenge.settings);
      } on FormatException {
        // Nobody uses this friend code, so trying again would not help.
        status = ChallengeStatus.rejected;
      }
      await _cache.setStatus(challenge.id, status);
    }
  }

  Future<void> _upload(FriendChallenge challenge, GameSettings settings) =>
      _store.send(
        id: challenge.id,
        senderUid: challenge.senderUid,
        recipientUid: challenge.recipientUid,
        settings: settings,
        questions: challenge.readQuestions(),
      );
}
