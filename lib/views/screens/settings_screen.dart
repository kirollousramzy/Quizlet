import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_spacing.dart';
import '../widgets/two_pane.dart';
import '../../view_models/app_settings.dart';
import '../../services/quiz_notifications.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _saving = false;

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _save(Future<void> Function() change) async {
    setState(() => _saving = true);
    try {
      await change();
    } catch (_) {
      if (mounted) _message('Could not save this setting. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggle(
    AppSettings settings,
    NotificationKind kind,
    bool value,
  ) => _save(() async {
    final notifications = QuizNotifications.instance;
    if (value && !await notifications.requestPermission()) {
      if (mounted) _message('Allow Quiz Arena notifications in Android settings.');
      return;
    }
    await settings.setNotification(kind, value);
    await notifications.updateSchedule();
  });

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettings>();
    final titleStyle = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: ListView(
              padding: EdgeInsets.all(context.space.lg),
              children: [
                TwoPane(first: [
                Text('Appearance', style: titleStyle),
                SizedBox(height: context.space.sm),
                DropdownButtonFormField<ThemeMode>(
                  initialValue: settings.theme,
                  decoration: const InputDecoration(labelText: 'Theme'),
                  items: const [
                    DropdownMenuItem(
                      value: ThemeMode.system,
                      child: Text('Use device setting'),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.light,
                      child: Text('Light'),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.dark,
                      child: Text('Dark'),
                    ),
                  ],
                  onChanged: _saving
                      ? null
                      : (mode) {
                          if (mode != null) {
                            _save(() => settings.setTheme(mode));
                          }
                        },
                ),
                ], second: [
                Text('Notifications', style: titleStyle),
                SizedBox(height: context.space.sm),
                if (QuizNotifications.supported)
                  for (final kind in NotificationKind.values)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(kind.title),
                      subtitle: Text(kind.detail),
                      value: settings.enabled(kind),
                      onChanged: _saving
                          ? null
                          : (value) => _toggle(settings, kind, value),
                    )
                else
                  const Text('Notifications are available on Android.'),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
