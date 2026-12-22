import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizlet/view_models/app_settings.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  // AppSettings keeps one preferences object, so set the fake store once.
  setUpAll(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('uses the system theme and all notifications on first launch', () async {
    final settings = await AppSettings.load();

    expect(settings.theme, ThemeMode.system);
    for (final kind in NotificationKind.values) {
      expect(settings.enabled(kind), isTrue);
    }
  });

  test('saves the theme and restores it on the next launch', () async {
    final settings = await AppSettings.load();
    var notified = false;
    settings.addListener(() => notified = true);

    await settings.setTheme(ThemeMode.dark);

    expect(settings.theme, ThemeMode.dark);
    expect(notified, isTrue);
    expect((await AppSettings.load()).theme, ThemeMode.dark);
  });

  test('saves notification choices', () async {
    final settings = await AppSettings.load();

    await settings.setNotification(NotificationKind.daily, true);
    await settings.setNotification(NotificationKind.streak, true);
    await settings.setNotification(NotificationKind.streak, false);

    final restored = await AppSettings.load();
    expect(restored.enabled(NotificationKind.daily), isTrue);
    expect(restored.enabled(NotificationKind.streak), isFalse);
  });
}
