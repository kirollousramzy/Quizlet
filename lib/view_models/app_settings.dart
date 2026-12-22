import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum NotificationKind {
  challenges('Friend challenges', 'New challenges and completed results'),
  daily('Daily challenge', 'An evening reminder to play today’s round'),
  streak('Streak reminder', 'A reminder when your streak is about to end');

  const NotificationKind(this.title, this.detail);

  final String title;
  final String detail;

  String get key => 'notifications.$name';
}

class AppSettings extends ChangeNotifier {
  AppSettings(this._theme, this._notifications);

  static final preferences = SharedPreferencesAsync();
  ThemeMode _theme;
  final Set<NotificationKind> _notifications;

  ThemeMode get theme => _theme;
  bool enabled(NotificationKind kind) => _notifications.contains(kind);

  static Future<AppSettings> load() async {
    final themeName = await preferences.getString('themeMode');
    return AppSettings(
      ThemeMode.values.firstWhere(
        (mode) => mode.name == themeName,
        orElse: () => ThemeMode.system,
      ),
      await loadNotifications(),
    );
  }

  /// Notifications are on until the player turns them off.
  static Future<Set<NotificationKind>> loadNotifications() async => {
    for (final kind in NotificationKind.values)
      if (await preferences.getBool(kind.key) != false) kind,
  };

  Future<void> setTheme(ThemeMode value) async {
    await preferences.setString('themeMode', value.name);
    _theme = value;
    notifyListeners();
  }

  Future<void> setNotification(NotificationKind kind, bool enabled) async {
    await preferences.setBool(kind.key, enabled);
    if (enabled) {
      _notifications.add(kind);
    } else {
      _notifications.remove(kind);
    }
    notifyListeners();
  }
}
