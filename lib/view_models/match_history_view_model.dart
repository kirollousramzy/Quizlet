import 'package:flutter/foundation.dart';

import '../models/match_result.dart';
import '../repositories/match_repository.dart';

/// View-model of the match history: the saved rounds of one player and
/// opening a round to review it.
class MatchHistoryViewModel extends ChangeNotifier {
  /// [repository] can be replaced in tests.
  MatchHistoryViewModel({required this.ownerUid, MatchRepository? repository})
    : _repository = repository ?? MatchRepository();

  final String ownerUid;
  final MatchRepository _repository;

  late Future<List<MatchSummary>> matches = _repository.loadHistory(ownerUid);

  /// The match being opened, so its row can show a spinner.
  String? openingId;

  bool _disposed = false;

  static String titleOf(MatchSummary match) =>
      match.isSample ? 'Sample round' : match.category;

  static String playersOf(MatchSummary match) =>
      match.playerCount == 1 ? 'Solo' : '${match.playerCount} players';

  void refresh() {
    matches = _repository.loadHistory(ownerUid);
    _notify();
  }

  /// Loads every answer of [summary]. Returns null if another match is
  /// already opening; throws if it cannot be loaded.
  Future<MatchResult?> open(MatchSummary summary) async {
    if (openingId != null) return null;
    openingId = summary.id;
    _notify();
    try {
      return await _repository.loadMatch(ownerUid, summary.id);
    } finally {
      openingId = null;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
