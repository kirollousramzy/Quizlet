import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';

import '../view_models/app_settings.dart';
import '../data/firebase/challenge_store.dart';
import '../data/local/daily_progress.dart';

const _notificationTask = 'quizlet.notices';

@pragma('vm:entry-point')
void quizNotificationWorker() {
  Workmanager().executeTask((task, _) async {
    if (task != _notificationTask) return true;
    try {
      await Firebase.initializeApp();
      final user = await FirebaseAuth.instance.authStateChanges().first.timeout(
        const Duration(seconds: 10),
      );
      await QuizNotifications.instance.check(user);
      return true;
    } catch (error) {
      debugPrint('Could not check Quizlet notifications: $error');
      return false;
    }
  });
}

class QuizNotifications {
  QuizNotifications._();

  static final instance = QuizNotifications._();
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final _plugin = FlutterLocalNotificationsPlugin();
  final tapped = ValueNotifier<String?>(null);
  Future<bool?>? _initializing;
  bool _checking = false;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<bool?> _startPlugin() => _initializing ??= _plugin.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('ic_quizlet_notice'),
    ),
    onDidReceiveNotificationResponse: (response) =>
        tapped.value = response.payload,
  );

  Future<void> initialize() async {
    if (!supported) return;
    await _startPlugin();
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      tapped.value = launch?.notificationResponse?.payload;
    }
    await Workmanager().initialize(quizNotificationWorker);
    await updateSchedule();
  }

  Future<bool> requestPermission() async {
    if (!supported) return false;
    await _startPlugin();
    return await _android?.requestNotificationsPermission() ?? false;
  }

  Future<void> updateSchedule() async {
    if (!supported) return;
    final enabled = await AppSettings.loadNotifications();
    if (enabled.isEmpty) {
      await Workmanager().cancelByUniqueName(_notificationTask);
      await clear();
      return;
    }
    // Android batches background work, so these are approximate check intervals.
    await Workmanager().registerPeriodicTask(
      _notificationTask,
      _notificationTask,
      frequency: const Duration(minutes: 15),
    );
    if (Firebase.apps.isNotEmpty) {
      unawaited(check(FirebaseAuth.instance.currentUser));
    }
  }

  Future<void> clear() async {
    if (supported) await _plugin.cancelAll();
  }

  Future<void> check(User? user) async {
    if (!supported || user == null || _checking) return;
    _checking = true;
    try {
      await _startPlugin();
      if (await _android?.areNotificationsEnabled() != true) return;
      final kinds = await AppSettings.loadNotifications();
      if (kinds.isEmpty) return;
      await _checkDailyReminders(user.uid, kinds);
      if (!user.isAnonymous && kinds.contains(NotificationKind.challenges)) {
        await _checkChallenges(user.uid);
      }
    } catch (error) {
      debugPrint('Could not check Quizlet notifications: $error');
    } finally {
      _checking = false;
    }
  }

  Future<void> _checkDailyReminders(
    String uid,
    Set<NotificationKind> kinds,
  ) async {
    final now = DateTime.now();
    if (now.hour < 18 ||
        !kinds.any(
          (kind) =>
              kind == NotificationKind.daily || kind == NotificationKind.streak,
        )) {
      return;
    }
    final progress = await DailyProgressStore().load(uid);
    if (progress.playedToday(now)) return;
    final date = DailyProgress.dateKey(now);
    if (now.hour >= 21 &&
        progress.atRisk(now) &&
        kinds.contains(NotificationKind.streak)) {
      await _showOnce(
        uid,
        'streak.$date',
        'Keep your quiz streak',
        'Play today’s challenge before midnight.',
        'daily',
      );
    } else if (kinds.contains(NotificationKind.daily)) {
      await _showOnce(
        uid,
        'daily.$date',
        'Daily challenge',
        'Today’s trivia round is ready to play.',
        'daily',
      );
    }
  }

  Future<void> _checkChallenges(String uid) async {
    final store = ChallengeStore(FirebaseFirestore.instance);
    final challenges = await store.loadInbox(uid);
    for (final challenge in challenges) {
      final resultKey = 'result.${challenge.id}';
      if (await AppSettings.preferences.getBool(_seen(uid, resultKey)) ==
          true) {
        continue;
      }
      final scores = await store.loadScores(challenge.id);
      if (scores.containsKey(challenge.senderUid) &&
          scores.containsKey(challenge.recipientUid)) {
        await _showOnce(
          uid,
          resultKey,
          'Challenge result ready',
          'See how you and your friend scored.',
          challenge.id,
        );
      } else if (challenge.recipientUid == uid && !scores.containsKey(uid)) {
        await _showOnce(
          uid,
          'incoming.${challenge.id}',
          'New friend challenge',
          'You have a new trivia challenge.',
          challenge.id,
        );
      }
    }
  }

  String _seen(String uid, String event) => 'notice.$uid.$event';

  Future<void> _showOnce(
    String uid,
    String event,
    String title,
    String body,
    String target,
  ) async {
    if (FirebaseAuth.instance.currentUser?.uid != uid) return;
    final key = _seen(uid, event);
    if (await AppSettings.preferences.getBool(key) == true) return;
    // A stable ID replaces the same notification if two checks overlap.
    final id = key.codeUnits.fold(
      0,
      (id, code) => (id * 31 + code) & 0x7fffffff,
    );
    await _plugin.show(
      id,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'quizlet_updates',
          'Quiz Arena updates',
          importance: Importance.defaultImportance,
          onlyAlertOnce: true,
        ),
      ),
      payload: '$uid|$target',
    );
    await AppSettings.preferences.setBool(key, true);
  }
}
