import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/local_player.dart';
import '../repositories/player_repository.dart';
import 'profile_view_model.dart';
import 'score_sync_controller.dart';

/// The saved data on the phone could not be opened.
class LocalDataUnavailable implements Exception {
  const LocalDataUnavailable();
}

/// View-model of the app start: opens the encrypted database, connects to
/// Firebase and follows who is signed in, updating the profile and the
/// score sync for each change.
class SessionViewModel {
  /// [openDatabase], [initializeFirebase] and [userChanges] can be
  /// replaced in tests.
  SessionViewModel({
    required this.profile,
    required this.sync,
    Future<void> Function()? openDatabase,
    Future<void> Function()? initializeFirebase,
    Stream<User?> Function()? userChanges,
  }) : _openDatabase = openDatabase ?? PlayerRepository.openDatabase,
       _initializeFirebase =
           initializeFirebase ?? (() => Firebase.initializeApp()),
       _userChanges =
           userChanges ?? (() => FirebaseAuth.instance.userChanges());

  final ProfileViewModel profile;
  final ScoreSyncController sync;
  final Future<void> Function() _openDatabase;
  final Future<void> Function() _initializeFirebase;
  final Stream<User?> Function() _userChanges;
  bool _closed = false;

  /// The signed-in user, or null when nobody is signed in. Errors with
  /// [LocalDataUnavailable] if the database cannot be opened.
  Stream<User?> watch() async* {
    try {
      await _openDatabase();
    } catch (_) {
      throw const LocalDataUnavailable();
    }
    await _initializeFirebase();
    await for (final user in _userChanges()) {
      if (_closed) return;
      await profile.setPlayer(
        user == null
            ? null
            : LocalPlayer(
                uid: user.uid,
                isGuest: user.isAnonymous,
                email: user.email,
              ),
      );
      if (_closed) return;
      // Guests have no leaderboard scores to upload.
      sync.setOwner(user == null || user.isAnonymous ? null : user.uid);
      yield user;
    }
  }

  static String errorMessage(Object? error) => error is LocalDataUnavailable
      ? 'Could not open saved data.'
      : 'Could not connect to Firebase.';

  /// Stops updating the profile and the score sync.
  void close() => _closed = true;
}
