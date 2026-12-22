import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quizlet/data/local/daily_progress.dart';
import 'package:quizlet/view_models/home_view_model.dart';
import 'package:quizlet/services/quiz_notifications.dart';
import 'package:quizlet/repositories/match_repository.dart';

class MockFirebaseAuth extends Mock implements FirebaseAuth {}

class MockUser extends Mock implements User {}

class MockDailyProgressStore extends Mock implements DailyProgressStore {}

class MockQuizNotifications extends Mock implements QuizNotifications {}

MockUser user(String uid, {bool anonymous = false}) {
  final created = MockUser();
  when(() => created.uid).thenReturn(uid);
  when(() => created.isAnonymous).thenReturn(anonymous);
  return created;
}

void main() {
  late MockFirebaseAuth auth;
  late MockDailyProgressStore daily;
  late MockQuizNotifications notifications;
  late ValueNotifier<String?> tapped;

  setUpAll(() => registerFallbackValue(MockUser()));

  setUp(() {
    auth = MockFirebaseAuth();
    daily = MockDailyProgressStore();
    notifications = MockQuizNotifications();
    tapped = ValueNotifier(null);
    when(() => notifications.tapped).thenReturn(tapped);
    when(() => notifications.check(any())).thenAnswer((_) async {});
    when(() => notifications.clear()).thenAnswer((_) async {});
    when(
      () => daily.load(any()),
    ).thenAnswer((_) async => const DailyProgress('2026-12-16', 3));
  });

  HomeViewModel model({bool notificationsSupported = false}) {
    final created = HomeViewModel(
      auth: auth,
      repository: MatchRepository(daily: daily),
      notifications: notifications,
      notificationsSupported: notificationsSupported,
    );
    addTearDown(created.dispose);
    return created;
  }

  group('daily streak', () {
    test('loads the signed-in player’s streak', () async {
      final me = user('me');
      when(() => auth.currentUser).thenReturn(me);

      final progress = await model().daily;

      expect(progress.days, 3);
      verify(() => daily.load('me')).called(1);
    });

    test('is empty when nobody is signed in', () async {
      when(() => auth.currentUser).thenReturn(null);

      final progress = await model().daily;

      expect(progress.days, 0);
      verifyNever(() => daily.load(any()));
    });

    test('reloads when the app comes back', () async {
      final me = user('me');
      when(() => auth.currentUser).thenReturn(me);
      final home = model();
      await home.daily;

      home.onLifecycleChanged(AppLifecycleState.resumed);
      await home.daily;

      verify(() => daily.load('me')).called(2);
    });
  });

  group('canChallenge', () {
    test('is false without a player', () {
      when(() => auth.currentUser).thenReturn(null);
      expect(model().canChallenge, isFalse);
    });

    test('is false for a guest', () {
      final guest = user('g', anonymous: true);
      when(() => auth.currentUser).thenReturn(guest);
      expect(model().canChallenge, isFalse);
    });

    test('is true for a signed-in account', () {
      final me = user('me');
      when(() => auth.currentUser).thenReturn(me);
      expect(model().canChallenge, isTrue);
    });
  });

  group('parseNotificationPayload', () {
    test('opens the daily challenge', () {
      expect(HomeViewModel.parseNotificationPayload('me|daily', user('me')), (
        daily: true,
        challengeId: null,
      ));
    });

    test('opens a friend challenge', () {
      expect(HomeViewModel.parseNotificationPayload('me|c1', user('me')), (
        daily: false,
        challengeId: 'c1',
      ));
    });

    test('ignores a notification for another player', () {
      expect(
        HomeViewModel.parseNotificationPayload('other|daily', user('me')),
        isNull,
      );
    });

    test('ignores a friend challenge for a guest', () {
      expect(
        HomeViewModel.parseNotificationPayload(
          'g|c1',
          user('g', anonymous: true),
        ),
        isNull,
      );
    });

    test('ignores a malformed payload or no player', () {
      expect(
        HomeViewModel.parseNotificationPayload('nonsense', user('me')),
        isNull,
      );
      expect(HomeViewModel.parseNotificationPayload('me|daily', null), isNull);
    });
  });

  test('takeNotificationTarget reads and clears the tapped one', () {
    final me = user('me');
    when(() => auth.currentUser).thenReturn(me);
    tapped.value = 'me|daily';
    final home = model();

    expect(home.takeNotificationTarget()?.daily, isTrue);
    expect(tapped.value, isNull);
    expect(home.takeNotificationTarget(), isNull);
  });

  group('signOut', () {
    test('signs out and clears the notifications', () async {
      when(() => auth.signOut()).thenAnswer((_) async {});

      expect(await model().signOut(), isNull);
      verify(() => notifications.clear()).called(1);
    });

    test('reports a failed sign-out', () async {
      when(
        () => auth.signOut(),
      ).thenThrow(FirebaseAuthException(code: 'network-request-failed'));

      expect(await model().signOut(), contains('Could not sign out'));
      verifyNever(() => notifications.clear());
    });
  });

  group('notification checks', () {
    test('check right away when notifications are supported', () {
      final me = user('me');
      when(() => auth.currentUser).thenReturn(me);

      model(notificationsSupported: true).startNotificationChecks();

      verify(() => notifications.check(me)).called(1);
    });

    test('asks for the permission when notifications are supported', () {
      when(
        () => notifications.requestPermission(),
      ).thenAnswer((_) async => true);

      model(notificationsSupported: true).askForNotifications();

      verify(() => notifications.requestPermission()).called(1);
    });

    test('do nothing where notifications are not supported', () {
      final me = user('me');
      when(() => auth.currentUser).thenReturn(me);

      model().startNotificationChecks();

      verifyNever(() => notifications.check(any()));
    });
  });
}
