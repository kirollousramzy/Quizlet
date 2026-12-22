import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

import '../models/daily_progress.dart';
import '../repositories/match_repository.dart';
import '../services/quiz_notifications.dart';

/// Where a tapped notification should take the player.
typedef NotificationTarget = ({bool daily, String? challengeId});

/// View-model of the home screen: the daily streak, the notification checks
/// and which modes the signed-in player can open.
class HomeViewModel extends ChangeNotifier {
  /// [auth], [repository] and [notifications] can be replaced in tests.
  HomeViewModel({
    FirebaseAuth? auth,
    MatchRepository? repository,
    QuizNotifications? notifications,
    bool? notificationsSupported,
  }) : _injectedAuth = auth,
       _repository = repository ?? MatchRepository(),
       _injectedNotifications = notifications,
       _notificationsSupported = notificationsSupported;

  final FirebaseAuth? _injectedAuth;
  final MatchRepository _repository;
  final QuizNotifications? _injectedNotifications;
  final bool? _notificationsSupported;
  late final FirebaseAuth _auth = _injectedAuth ?? FirebaseAuth.instance;
  late final QuizNotifications notifications =
      _injectedNotifications ?? QuizNotifications.instance;

  late Future<DailyProgress> daily = _loadDaily();
  Timer? _notificationTimer;
  bool _disposed = false;

  User? get user => _auth.currentUser;

  /// Guests cannot send friend challenges.
  bool get canChallenge {
    final current = user;
    return current != null && !current.isAnonymous;
  }

  Future<DailyProgress> _loadDaily() async {
    final uid = user?.uid;
    return uid == null ? const DailyProgress(null, 0) : _repository.loadDaily(uid);
  }

  /// Reloads the streak, for example after the daily challenge.
  void refreshDaily() {
    daily = _loadDaily();
    if (!_disposed) notifyListeners();
  }

  /// Asks for the notification permission. Android only shows the question
  /// until the player has answered it.
  void askForNotifications() {
    if (!(_notificationsSupported ?? QuizNotifications.supported)) return;
    unawaited(notifications.requestPermission().catchError((_) => false));
  }

  /// Checks for new challenges and reminders now and then every minute.
  void startNotificationChecks() {
    _notificationTimer?.cancel();
    if (!(_notificationsSupported ?? QuizNotifications.supported)) return;
    void check() => unawaited(notifications.check(user));
    check();
    _notificationTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => check(),
    );
  }

  void stopNotificationChecks() => _notificationTimer?.cancel();

  /// Refreshes the screen when the app comes back and pauses the checks
  /// while it is in the background.
  void onLifecycleChanged(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshDaily();
      startNotificationChecks();
    } else {
      stopNotificationChecks();
    }
  }

  /// Reads and clears the tapped notification. Returns where to go, or null
  /// if there is nothing to open for the signed-in player.
  NotificationTarget? takeNotificationTarget() {
    final payload = notifications.tapped.value;
    if (payload == null) return null;
    notifications.tapped.value = null;
    return parseNotificationPayload(payload, user);
  }

  /// A payload is "uid|daily" or "uid|challengeId".
  static NotificationTarget? parseNotificationPayload(
    String payload,
    User? user,
  ) {
    final parts = payload.split('|');
    if (parts.length != 2 || user == null || user.uid != parts.first) {
      return null;
    }
    if (parts.last == 'daily') return (daily: true, challengeId: null);
    if (user.isAnonymous) return null;
    return (daily: false, challengeId: parts.last);
  }

  /// Signs out. Returns an error message, or null on success.
  Future<String?> signOut() async {
    try {
      await _auth.signOut();
    } on FirebaseAuthException {
      return 'Could not sign out. Try again.';
    }
    unawaited(
      notifications.clear().catchError((Object error) {
        debugPrint('Could not clear notifications: $error');
      }),
    );
    return null;
  }

  @override
  void dispose() {
    _disposed = true;
    _notificationTimer?.cancel();
    super.dispose();
  }
}
