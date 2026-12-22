import '../data/local/accuracy_store.dart';
import '../data/local/daily_progress.dart';
import '../data/local/match_history_store.dart';
import '../models/local_player.dart';
import '../models/match_result.dart';

/// Match history, accuracy and the daily streak, saved on the phone.
class MatchRepository {
  /// [history] and [daily] can be replaced in tests.
  MatchRepository({MatchHistoryStore? history, DailyProgressStore? daily})
    : _history = history ?? MatchHistoryStore.instance,
      _injectedDaily = daily;

  final MatchHistoryStore _history;
  final DailyProgressStore? _injectedDaily;
  late final _daily = _injectedDaily ?? DailyProgressStore();

  Future<void> save(
    MatchResult match, {
    required LocalPlayer owner,
    required bool isPack,
    String? challengeId,
  }) => _history.save(
    match,
    owner: owner,
    isPack: isPack,
    challengeId: challengeId,
  );

  Future<List<MatchSummary>> loadHistory(String uid) =>
      _history.loadHistory(uid);

  Future<MatchResult> loadMatch(String uid, String id) =>
      _history.loadMatch(uid, id);

  Future<AccuracyStats> loadAccuracy(String uid) => AccuracyStore().load(uid);

  Future<DailyProgress> loadDaily(String uid) => _daily.load(uid);

  Future<void> recordDaily(String uid, DateTime day) => _daily.record(uid, day);
}
