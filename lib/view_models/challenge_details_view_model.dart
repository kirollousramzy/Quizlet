import 'package:flutter/foundation.dart';

import '../core/game_engine.dart';
import '../models/friend_challenge.dart';
import '../models/trivia_question.dart';
import '../repositories/challenge_repository.dart';

/// View-model of one friend challenge: its details, both scores and whether
/// the player's own attempt is still waiting to sync.
class ChallengeDetailsViewModel extends ChangeNotifier {
  /// [repository] can be replaced in tests.
  ChallengeDetailsViewModel({
    required this.id,
    required this.uid,
    ChallengeRepository? repository,
  }) : _repository = repository ?? ChallengeRepository();

  final String id;
  final String uid;
  final ChallengeRepository _repository;

  late final Stream<FriendChallenge?> challenge = _repository.watchChallenge(id);
  late final Stream<Map<String, int>> scores = _repository.watchScores(id);

  /// Whether the player finished this challenge but the score is not
  /// uploaded yet. A second attempt is not allowed meanwhile.
  late Future<bool> pending = _hasPendingScore();

  /// True while the player is on the question screen for this challenge.
  bool playing = false;

  bool _disposed = false;

  Future<bool> _hasPendingScore() => _repository.hasPendingScore(uid, id);

  /// Checks the saved attempt again, for example after a round is saved.
  void refreshPending() {
    pending = _hasPendingScore();
    _notify();
  }

  void setPlaying(bool value) {
    playing = value;
    if (!value) pending = _hasPendingScore();
    _notify();
  }

  Future<List<TriviaQuestion>> loadQuestions() => _repository.loadQuestions(id);

  /// The player's and the friend's points, null while not played yet.
  ({int? yours, int? theirs}) scoresFor(
    FriendChallenge challenge,
    Map<String, int> scores,
  ) {
    final otherUid = challenge.senderUid == uid
        ? challenge.recipientUid
        : challenge.senderUid;
    return (yours: scores[uid], theirs: scores[otherUid]);
  }

  /// The result text once both players have finished.
  String outcome(int yours, int theirs) => compareChallenge(yours, theirs).label;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
