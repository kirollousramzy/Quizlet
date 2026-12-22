import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/accuracy_stats.dart';
import '../models/daily_progress.dart';
import '../models/local_player.dart';
import '../repositories/match_repository.dart';
import '../repositories/player_repository.dart';

class ProfileViewModel extends ChangeNotifier {
  /// [repository] can be replaced in tests.
  ProfileViewModel({PlayerRepository? repository}) : _injected = repository;

  final PlayerRepository? _injected;
  late final _repository = _injected ?? PlayerRepository();
  final _matches = MatchRepository();
  StreamSubscription<LocalPlayer>? _updates;
  LocalPlayer? _player;

  LocalPlayer? get player => _player;

  Future<DailyProgress> loadDaily() => _matches.loadDaily(_player!.uid);

  Future<AccuracyStats> loadAccuracy(String uid) => _matches.loadAccuracy(uid);

  /// Uploads a nickname chosen offline, before the queued scores.
  Future<void> uploadQueuedNickname() async {
    final account = _player;
    if (account == null || account.isGuest) return;
    final claimed = await _repository.uploadQueuedNickname(account.uid);
    if (!claimed && _player?.uid == account.uid) await setPlayer(account);
  }

  Future<void> setPlayer(LocalPlayer? account) async {
    await _updates?.cancel();
    _player = account;
    if (account != null) {
      try {
        _player = await _repository.open(account);
      } catch (error) {
        debugPrint('Could not load the saved profile: $error');
      }
      if (!account.isGuest) {
        _updates = _repository
            .watchProfile(account)
            .listen(
              (updated) {
                _player = updated;
                notifyListeners();
              },
              onError: (Object error) {
                debugPrint('Using the saved profile: $error');
              },
            );
      }
    }
    notifyListeners();
  }

  static String? validateNickname(String? input) {
    final name = input?.trim() ?? '';
    if (name.runes.length < 3 || name.runes.length > 15) {
      return 'Use 3 to 15 characters.';
    }
    if (RegExp(r'[/\p{C}]', unicode: true).hasMatch(name)) {
      return 'Remove slashes or control characters.';
    }
    return null;
  }

  Future<String?> saveNickname(String input) async {
    final account = _player;
    if (account == null || account.isGuest) {
      return 'Sign in to pick a nickname.';
    }
    final error = validateNickname(input);
    if (error != null) return error;
    final name = input.trim();
    try {
      final claimed = await _repository.saveNickname(account.uid, name);
      if (!claimed) return 'That nickname is taken. Try another.';
      if (_player?.uid == account.uid) {
        _player = account.withNickname(name);
        notifyListeners();
      }
      return null;
    } catch (_) {
      return 'Could not save your nickname. Try again online.';
    }
  }

  @override
  void dispose() {
    _updates?.cancel();
    super.dispose();
  }
}
