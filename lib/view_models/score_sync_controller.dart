import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';

import '../data/firebase/firestore_score_store.dart';
import '../data/local/pending_score_store.dart';

class ScoreSyncController extends ChangeNotifier with WidgetsBindingObserver {
  /// [uploadProfile] uploads other offline changes first. [queue] and [cloud]
  /// can be replaced in tests.
  ScoreSyncController({
    this.uploadProfile,
    PendingScoreStore? queue,
    FirestoreScoreStore? cloud,
  }) : _queue = queue ?? PendingScoreStore(),
       _injectedCloud = cloud {
    WidgetsBinding.instance.addObserver(this);
  }

  final Future<void> Function()? uploadProfile;
  final PendingScoreStore _queue;
  final FirestoreScoreStore? _injectedCloud;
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
        await uploadProfile?.call();
      } catch (_) {
        // The scores can still upload; the nickname is tried again later.
        _failed = true;
      }
      final scores = await _queue.load(uid);
      if (_disposed || _ownerUid != uid) return;
      _pendingCount = scores.length;
      notifyListeners();
      final cloud =
          _injectedCloud ?? FirestoreScoreStore(FirebaseFirestore.instance);
      for (final score in scores) {
        if (_disposed || !_active || _ownerUid != uid) break;
        try {
          await cloud.upload(score).timeout(const Duration(seconds: 15));
          await _queue.remove(score);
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
