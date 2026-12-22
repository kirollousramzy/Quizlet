import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:quizlet/data/local/daily_progress.dart';
import 'package:quizlet/views/screens/home_screen.dart';
import 'package:quizlet/view_models/home_view_model.dart';
import 'package:quizlet/data/local/player_store.dart';
import 'package:quizlet/view_models/profile_view_model.dart';
import 'package:quizlet/services/quiz_notifications.dart';
import 'package:quizlet/view_models/score_sync_controller.dart';
import 'package:quizlet/repositories/match_repository.dart';

import '../helpers/question_harness.dart';

class MockFirebaseAuth extends Mock implements FirebaseAuth {}

class MockUser extends Mock implements User {}

class MockDailyProgressStore extends Mock implements DailyProgressStore {}

class MockQuizNotifications extends Mock implements QuizNotifications {}

const guest = LocalPlayer(uid: 'guest1', isGuest: true);
const member = LocalPlayer(uid: 'me', isGuest: false);

void main() {
  late MockFirebaseAuth auth;
  late MockDailyProgressStore daily;
  late MockQuizNotifications notifications;

  setUpAll(() {
    registerFallbackValue(guest);
    registerFallbackValue(MockUser());
  });

  setUp(() {
    auth = MockFirebaseAuth();
    daily = MockDailyProgressStore();
    notifications = MockQuizNotifications();
    when(() => notifications.tapped).thenReturn(ValueNotifier(null));
    when(() => notifications.check(any())).thenAnswer((_) async {});
    when(() => notifications.clear()).thenAnswer((_) async {});
    when(() => daily.load(any())).thenAnswer(
      (_) async => DailyProgress(DailyProgress.dateKey(DateTime.now()), 3),
    );
  });

  Future<void> pumpHome(
    WidgetTester tester,
    LocalPlayer player, {
    Size size = const Size(400, 1200),
  }) async {
    final user = MockUser();
    when(() => user.uid).thenReturn(player.uid);
    when(() => user.isAnonymous).thenReturn(player.isGuest);
    when(() => auth.currentUser).thenReturn(user);

    final players = MockPlayerRepository();
    when(() => players.open(any())).thenAnswer(
      (call) async => call.positionalArguments.single as LocalPlayer,
    );
    when(
      () => players.watchProfile(any()),
    ).thenAnswer((_) => const Stream.empty());
    final profile = ProfileViewModel(repository: players);
    await profile.setPlayer(player);
    final sync = ScoreSyncController();
    addTearDown(sync.dispose);

    final home = HomeViewModel(
      auth: auth,
      repository: MatchRepository(daily: daily),
      notifications: notifications,
      notificationsSupported: false,
    );
    addTearDown(home.dispose);

    setScreenSize(tester, size);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ProfileViewModel>.value(value: profile),
          ChangeNotifierProvider<ScoreSyncController>.value(value: sync),
        ],
        child: MaterialApp(home: HomeScreen(viewModel: home)),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows the daily challenge, streak and game modes', (
    tester,
  ) async {
    await pumpHome(tester, member);

    expect(find.text('Daily challenge'), findsOneWidget);
    expect(find.text('3 days'), findsOneWidget);
    for (final mode in [
      'Solo',
      'Pass-and-play',
      'Challenge a friend',
      'Question packs',
    ]) {
      expect(find.text(mode), findsOneWidget);
    }
  });

  testWidgets('asks a new account to choose a nickname', (tester) async {
    await pumpHome(tester, member);

    expect(find.text('Choose a nickname'), findsOneWidget);
  });

  testWidgets('does not ask a guest for a nickname', (tester) async {
    await pumpHome(tester, guest);

    expect(find.text('Choose a nickname'), findsNothing);
  });

  testWidgets('a guest is asked to sign in before challenging a friend', (
    tester,
  ) async {
    await pumpHome(tester, guest);

    await tester.ensureVisible(find.text('Challenge a friend'));
    await tester.tap(find.text('Challenge a friend'));
    await tester.pump();

    expect(
      find.text('Sign in with an account to challenge a friend.'),
      findsOneWidget,
    );
  });

  testWidgets('explains a failed sign-out', (tester) async {
    when(
      () => auth.signOut(),
    ).thenThrow(FirebaseAuthException(code: 'network-request-failed'));
    await pumpHome(tester, member);

    await tester.tap(find.byTooltip('Sign out'));
    await tester.pump();

    expect(find.text('Could not sign out. Try again.'), findsOneWidget);
  });

  testWidgets('puts the mode cards in two columns on a tablet', (tester) async {
    await pumpHome(tester, member, size: const Size(1000, 900));

    final solo = tester.getTopLeft(find.text('Solo'));
    final passAndPlay = tester.getTopLeft(find.text('Pass-and-play'));
    expect(passAndPlay.dy, solo.dy);
    expect(passAndPlay.dx, greaterThan(solo.dx));
  });
}
