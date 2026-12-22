import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:quizlet/data/firebase/challenge_store.dart';
import 'package:quizlet/data/local/accuracy_store.dart';
import 'package:quizlet/data/local/daily_progress.dart';
import 'package:quizlet/data/local/match_history_store.dart';
import 'package:quizlet/data/local/pending_score_store.dart';
import 'package:quizlet/models/match_result.dart';
import 'package:quizlet/view_models/app_settings.dart';
import 'package:quizlet/view_models/challenge_details_view_model.dart';
import 'package:quizlet/view_models/daily_challenge_view_model.dart';
import 'package:quizlet/view_models/match_history_view_model.dart';
import 'package:quizlet/view_models/profile_view_model.dart';
import 'package:quizlet/view_models/score_sync_controller.dart';
import 'package:quizlet/views/screens/challenge_details_screen.dart';
import 'package:quizlet/views/screens/daily_challenge_screen.dart';
import 'package:quizlet/views/screens/match_history_screen.dart';
import 'package:quizlet/views/screens/profile_screen.dart';
import 'package:quizlet/views/screens/settings_screen.dart';
import 'package:quizlet/repositories/challenge_repository.dart';
import 'package:quizlet/repositories/match_repository.dart';

import '../helpers/fake_challenge_cache.dart';
import '../helpers/question_harness.dart';

class MockProfile extends Mock implements ProfileViewModel {}

class MockDaily extends Mock implements DailyProgressStore {}

class MockHistory extends Mock implements MatchHistoryStore {}

class MockQueue extends Mock implements PendingScoreStore {}

Future<void> show(WidgetTester tester, Widget screen) async {
  setScreenSize(tester, const Size(500, 1600));
  await tester.pumpWidget(MaterialApp(home: screen));
  for (var i = 0; i < 8; i++) {
    await tester.pump();
  }
}

void main() {
  testWidgets('Profile shows the player, streak and voice button', (
    tester,
  ) async {
    final profile = MockProfile();
    when(() => profile.player).thenReturn(testGuest);
    when(
      () => profile.loadDaily(),
    ).thenAnswer((_) async => DailyProgress(DailyProgress.dateKey(DateTime.now()), 3));
    when(
      () => profile.loadAccuracy(any()),
    ).thenAnswer((_) async => AccuracyStats.empty);
    final sync = ScoreSyncController();
    addTearDown(sync.dispose);

    setScreenSize(tester, const Size(900, 1600));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ProfileViewModel>.value(value: profile),
          ChangeNotifierProvider<ScoreSyncController>.value(value: sync),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('Guest'), findsOneWidget);
    expect(find.text('3 days'), findsOneWidget);
    expect(find.text('Friend challenges'), findsNothing);
    expect(find.byTooltip('Voice command'), findsOneWidget);
  });

  testWidgets('Settings shows the saved theme and the notifications', (
    tester,
  ) async {
    await show(
      tester,
      ChangeNotifierProvider(
        create: (_) => AppSettings(ThemeMode.dark, {NotificationKind.daily}),
        child: const SettingsScreen(),
      ),
    );

    expect(find.text('Dark'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNWidgets(3));
  });

  for (final (lastDay, text) in [
    ('2026-12-15', 'Play today’s challenge'),
    ('2026-12-16', 'You finished today’s challenge.'),
  ]) {
    testWidgets('Daily challenge last played $lastDay: $text', (tester) async {
      final store = MockDaily();
      when(
        () => store.load('me'),
      ).thenAnswer((_) async => DailyProgress(lastDay, 4));
      final model = DailyChallengeViewModel(
        uid: 'me',
        repository: MatchRepository(daily: store),
        clock: () => DateTime(2026, 12, 16, 20),
      );
      addTearDown(model.dispose);

      await show(tester, DailyChallengeScreen(uid: 'me', viewModel: model));

      expect(find.text(text), findsOneWidget);
    });
  }

  testWidgets('Match history lists the saved rounds', (tester) async {
    final store = MockHistory();
    when(() => store.loadHistory('me')).thenAnswer(
      (_) async => [
        MatchSummary(
          id: 'm1',
          playedAt: DateTime(2026, 12, 16),
          category: 'Science',
          playerCount: 1,
          score: 42,
          isSample: false,
        ),
      ],
    );
    final model = MatchHistoryViewModel(ownerUid: 'me',
      repository: MatchRepository(history: store),
    );
    addTearDown(model.dispose);

    await show(tester, MatchHistoryScreen(ownerUid: 'me', viewModel: model));

    expect(find.text('Science'), findsOneWidget);
    expect(find.text('42 pts'), findsOneWidget);
  });

  testWidgets('Challenge details compare both scores', (tester) async {
    final db = FakeFirebaseFirestore();
    await db.doc('challenges/c1').set({
      'senderUid': 'me',
      'recipientUid': 'friend',
      'category': 'Science',
      'difficulty': 'Easy',
      'questions': List.filled(5, 'q'),
      'createdAt': Timestamp.fromDate(DateTime(2026, 12, 16)),
    });
    await db.doc('challenges/c1/attempts/me').set({'points': 60});
    await db.doc('challenges/c1/attempts/friend').set({'points': 40});
    final queue = MockQueue();
    when(() => queue.load('me')).thenAnswer((_) async => []);
    final model = ChallengeDetailsViewModel(
      id: 'c1',
      uid: 'me',
      repository: ChallengeRepository(
        store: ChallengeStore(db),
        cache: FakeChallengeCache(),
        scores: queue,
      ),
    );
    addTearDown(model.dispose);

    await show(
      tester,
      ChallengeDetailsScreen(id: 'c1', uid: 'me', viewModel: model),
    );

    expect(find.text('Your score: 60'), findsOneWidget);
    expect(find.text('You won!'), findsOneWidget);
  });
}
