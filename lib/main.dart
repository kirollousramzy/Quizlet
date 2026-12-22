import 'package:flutter/material.dart';
import 'views/screens/loading_screen.dart';
import 'package:json_theme/json_theme.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:provider/provider.dart';

import 'core/app_spacing.dart';
import 'view_models/app_settings.dart';
import 'view_models/profile_view_model.dart';
import 'data/local/quiz_database.dart';
import 'repositories/challenge_repository.dart';
import 'repositories/question_pack_repository.dart';
import 'services/quiz_notifications.dart';
import 'view_models/score_sync_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final themeStrL = await rootBundle.loadString(
    'assets/themes/light_theme.json',
  );
  final themeJsonL = jsonDecode(themeStrL);
  final lightTheme = ThemeDecoder.decodeThemeData(themeJsonL)!;
  final themeStrD = await rootBundle.loadString(
    'assets/themes/dark_theme.json',
  );
  final themeJsonD = jsonDecode(themeStrD);
  final darkTheme = ThemeDecoder.decodeThemeData(themeJsonD)!;

  final settings = await AppSettings.load();
  // Lock the encrypted database while the app is in the background.
  QuizDatabase.closeWhenInactive();
  try {
    await QuizNotifications.instance.initialize();
  } catch (error) {
    debugPrint('Could not start notifications: $error');
  }
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider(create: (_) => ProfileViewModel()),
        ChangeNotifierProvider(
          create: (context) => ScoreSyncController(
            uploadChanges: () => _uploadChanges(context.read<ProfileViewModel>()),
          ),
        ),
      ],
      child: MyApp(darkTheme: darkTheme, lightTheme: lightTheme),
    ),
  );
}

/// Uploads the offline changes other than scores.
Future<void> _uploadChanges(ProfileViewModel profile) async {
  await profile.uploadQueuedNickname();
  final player = profile.player;
  if (player == null || player.isGuest) return;
  await ChallengeRepository().uploadQueued(player.uid);
  await QuestionPackRepository().uploadQueued(player.uid);
}

class MyApp extends StatelessWidget {
  final ThemeData darkTheme;
  final ThemeData lightTheme;
  const MyApp({super.key, required this.darkTheme, required this.lightTheme});

  // The root of the app: both themes, the saved theme choice and the first screen.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Quiz Arena',
      debugShowCheckedModeBanner: false,
      theme: lightTheme.copyWith(extensions: const [AppSpacing()]),
      darkTheme: darkTheme.copyWith(extensions: const [AppSpacing()]),
      themeMode: context.select((AppSettings settings) => settings.theme),
      home: const LoadingScreen(),
    );
  }
}
