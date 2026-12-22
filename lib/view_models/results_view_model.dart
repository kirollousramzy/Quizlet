import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/local_player.dart';
import '../models/match_result.dart';
import '../repositories/match_repository.dart';
import 'score_sync_controller.dart';

/// View-model of the results screen: the summary numbers of a round and
/// saving it to the match history, the daily streak and the score queue.
class ResultsViewModel extends ChangeNotifier {
  /// [repository] can be replaced in tests.
  ResultsViewModel({
    required this.result,
    this.owner,
    this.isPack = false,
    this.challengeId,
    this.dailyOwnerUid,
    this.dailyDate,
    this.onSaved,
    ScoreSyncController? sync,
    MatchRepository? repository,
  }) : _sync = sync,
       _repository = repository ?? MatchRepository() {
    // Without an owner (for example in a preview) nothing is saved.
    if (owner != null) saveRequest = _save();
  }

  final MatchResult result;
  final LocalPlayer? owner;
  final bool isPack;
  final String? challengeId;
  final String? dailyOwnerUid;
  final DateTime? dailyDate;
  final VoidCallback? onSaved;
  final ScoreSyncController? _sync;
  final MatchRepository _repository;

  /// The running or finished save, null when the round is not saved.
  Future<void>? saveRequest;

  bool _disposed = false;

  bool get isSolo => result.players.length == 1;

  int get correctCount => result.answers
      .where((answer) => answer.outcome == AnswerOutcome.correct)
      .length;

  int get totalSeconds =>
      result.answers.fold<int>(0, (total, answer) => total + answer.seconds);

  /// Share of correct answers, from 0 to 1.
  double get accuracy =>
      result.answers.isEmpty ? 0 : correctCount / result.answers.length;

  /// Tries the save again after it failed.
  void retrySave() {
    if (owner == null) return;
    saveRequest = _save();
    if (!_disposed) notifyListeners();
  }

  Future<void> _save() async {
    final player = owner!;
    await _repository.save(
      result,
      owner: player,
      isPack: isPack,
      challengeId: challengeId,
    );
    final dailyUid = dailyOwnerUid;
    final date = dailyDate;
    if (dailyUid != null && date != null && !result.isSample) {
      await _repository.recordDaily(dailyUid, date);
    }
    final sync = _sync;
    if (sync != null && sync.ownerUid == player.uid && !isPack) {
      unawaited(sync.sync());
    }
    onSaved?.call();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
