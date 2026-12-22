import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';

import '../repositories/score_repository.dart';

class ScoreSyncController extends ChangeNotifier with WidgetsBindingObserver {
  /// [uploadChanges] uploads the other offline changes first. [repository]
  /// can be replaced in tests.
  ScoreSyncController({
    this.uploadChanges,
    ScoreRepository? repository,
  }) : _repository = repository ?? ScoreRepository() {
    WidgetsBinding.instance.addObserver(this);
  }

  final Future<void> Function()? uploadChanges;
  final ScoreRepository _repository;
  String? _ownerUid;
  Timer? _retry;
  bool _active = true;
  bool _disposed = false;
  bool _busy = false;
  bool _requested = false;
  bool _failed = false;
  int _pendingCount = 0;

  String? get ownerUid => _ownerUid;
  bool get isSyncing => _busy;
  bool get hasFailed => _failed;
  int get pendingCount => _pendingCount;

  void setOwner(String? uid) {
    if (_ownerUid == uid) return;
    _retry?.cancel();
    _ownerUid = uid;
    _pendingCount = 0;
    _failed = false;
    notifyListeners();
    unawaited(sync());
  }

  Future<void> sync() async {
    final uid = _ownerUid;
    if (!_active || _disposed || uid == null) return;
    if (_busy) {
      _requested = true;
      return;
    }

    _retry?.cancel();
    _busy = true;
    _requested = false;
    _failed = false;
    try {
      try {
        await uploadChanges?.call();
      } catch (_) {
        // The scores can still upload; the other changes are tried again later.
        _failed = true;
      }
      final scores = await _repository.pending(uid);
      if (_disposed || _ownerUid != uid) return;
      _pendingCount = scores.length;
      notifyListeners();
      for (final score in scores) {
        if (_disposed || !_active || _ownerUid != uid) break;
        try {
          await _repository.upload(score);
          if (_ownerUid == uid) _pendingCount--;
        } on TimeoutException {
          if (_ownerUid == uid) _failed = true;
          break;
        } on FirebaseException catch (error) {
          if (_ownerUid == uid) _failed = true;
          if (error.code == 'unavailable' ||
              error.code == 'deadline-exceeded') {
            break;
          }
        } catch (_) {
          if (_ownerUid == uid) _failed = true;
        }
      }
    } catch (_) {
      if (_ownerUid == uid) _failed = true;
    } finally {
      _busy = false;
      if (!_disposed) {
        notifyListeners();
        if (_requested || _ownerUid != uid) {
          unawaited(sync());
        } else if (_active && _failed) {
          _retry = Timer(const Duration(seconds: 15), sync);
        }
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    if (_active) {
      unawaited(sync());
    } else {
      _retry?.cancel();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _retry?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
