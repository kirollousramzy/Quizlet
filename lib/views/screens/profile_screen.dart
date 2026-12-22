import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_spacing.dart';
import '../widgets/accuracy_chart.dart';
import 'challenges_screen.dart';
import '../../data/local/daily_progress.dart';
import '../../data/local/player_store.dart';
import '../widgets/leaderboard_card.dart';
import '../../view_models/leaderboard_view_model.dart';
import 'match_history_screen.dart';
import '../widgets/nickname_dialog.dart';
import '../widgets/voice_command_button.dart';
import '../../view_models/profile_view_model.dart';
import '../../view_models/score_sync_controller.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final _daily = context.read<ProfileViewModel>().loadDaily();

  late final LeaderboardViewModel _board;

  @override
  void initState() {
    super.initState();
    _board = LeaderboardViewModel(context.read<ScoreSyncController>());
  }

  @override
  void dispose() {
    _board.dispose();
    super.dispose();
  }

  void _open(Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  void _voiceCommand(String action, LocalPlayer player) {
    switch (action) {
      case 'history':
        _open(MatchHistoryScreen(ownerUid: player.uid));
      case 'challenges' when !player.isGuest:
        _open(ChallengesScreen(uid: player.uid));
      case 'settings':
        _open(const SettingsScreen());
      case 'weekly' || 'global':
        _board.select(action == 'weekly');
    }
  }

  final List<String> _weekDays = const ["M", "T", "W", "T", "F", "S", "S"];

  @override
  Widget build(BuildContext context) {
    final player = context.watch<ProfileViewModel>().player;
    if (player == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Profile Info"),
        actions: [
          VoiceCommandButton(
            commands: const {
              'history': ['history', 'match history'],
              'challenges': ['challenges', 'friend challenges'],
              'settings': ['settings'],
              'weekly': ['weekly', 'this week'],
              'global': ['global', 'leaderboard'],
            },
            onCommand: (action) => _voiceCommand(action, player),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
            onPressed: () => _open(const SettingsScreen()),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(context.space.lg),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Profile Header Card
                _buildProfileHeader(
                  theme,
                  colorScheme,
                  name: player.isGuest ? 'Guest' : player.displayName ?? 'Player',
                  email: player.email,
                  canEdit: !player.isGuest,
                ),
                SizedBox(height: context.space.lg),

                // Stats Summary (World Ranking, Points, Streak)
                FutureBuilder(
                  future: _daily,
                  builder: (context, snapshot) => ListenableBuilder(
                    listenable: _board,
                    builder: (context, _) => _buildStatsRow(
                      theme,
                      colorScheme,
                      snapshot.data?.streak(DateTime.now()),
                    ),
                  ),
                ),
                SizedBox(height: context.space.lg),

                // Accuracy charts from the saved solo matches.
                AccuracyCard(
                  ownerUid: player.uid,
                  load: context.read<ProfileViewModel>().loadAccuracy,
                ),
                SizedBox(height: context.space.lg),

                Card(
                  color: colorScheme.surfaceContainerLow,
                  child: ListTile(
                    leading: const Icon(Icons.history),
                    title: const Text('Match history'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(MatchHistoryScreen(ownerUid: player.uid)),
                  ),
                ),
                SizedBox(height: context.space.lg),

                if (!player.isGuest)
                  Card(
                    color: colorScheme.surfaceContainerLow,
                    child: ListTile(
                      leading: const Icon(Icons.flag_outlined),
                      title: const Text('Friend challenges'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _open(ChallengesScreen(uid: player.uid)),
                    ),
                  ),
                FutureBuilder(
                  future: _daily,
                  builder: (context, snapshot) => _buildStreakCard(
                    theme,
                    colorScheme,
                    snapshot.data ?? const DailyProgress(null, 0),
                  ),
                ),
                SizedBox(height: context.space.lg),

                LeaderboardCard(board: _board, nickname: player.displayName),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader(
    ThemeData theme,
    ColorScheme colorScheme, {
    required String name,
    required String? email,
    required bool canEdit,
  }) {
    return Card(
      elevation: 2,
      color: colorScheme.primaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(context.space.lg),
        child: Row(
          children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: colorScheme.primary,
              child: Icon(
                Icons.person,
                size: 40,
                color: colorScheme.onPrimary,
              ),
            ),
            SizedBox(width: context.space.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                  if (email != null) ...[
                    SizedBox(height: context.space.xs),
                    Text(
                      email,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onPrimaryContainer.withValues(
                          alpha: 0.8,
                        ),
                      ),
                    ),
                  ],
                  if (canEdit)
                    TextButton.icon(
                      onPressed: () => showNicknameDialog(context),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit nickname'),
                      style: TextButton.styleFrom(
                        foregroundColor: colorScheme.onPrimaryContainer,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsRow(ThemeData theme, ColorScheme colorScheme, int? streak) {
    final rank = _board.worldRank?.rank;
    final total = _board.total;
    final format = MaterialLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            theme,
            colorScheme,
            icon: Icons.emoji_events,
            iconColor: colorScheme.primary,
            label: "World Rank",
            value: rank == null ? '—' : '#${format.formatDecimal(rank)}',
          ),
        ),
        SizedBox(width: context.space.md),
        Expanded(
          child: _buildStatCard(
            theme,
            colorScheme,
            icon: Icons.stars,
            iconColor: colorScheme.secondary,
            label: "Total Score",
            value: total == null ? '—' : format.formatDecimal(total),
          ),
        ),
        SizedBox(width: context.space.md),
        Expanded(
          child: _buildStatCard(
            theme,
            colorScheme,
            icon: Icons.whatshot,
            iconColor: colorScheme.tertiary,
            label: "Streak",
            value: streak == null ? '—' : '$streak ${streak == 1 ? 'day' : 'days'}',
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(
    ThemeData theme,
    ColorScheme colorScheme, {
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: context.space.lg, horizontal: context.space.md),
        child: Column(
          children: [
            Icon(icon, color: iconColor, size: 28),
            SizedBox(height: context.space.sm),
            Text(
              value,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: context.space.xs),
            Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStreakCard(ThemeData theme, ColorScheme colorScheme, DailyProgress progress) {
    final today = DateTime.now();
    final last = DateTime.tryParse(progress.lastDay ?? '');
    final start = last == null
        ? null
        : DailyProgress.dateKey(DateTime(last.year, last.month, last.day - progress.days + 1));
    final active = List.generate(7, (i) {
      final date = DailyProgress.dateKey(
        DateTime(today.year, today.month, today.day - today.weekday + 1 + i),
      );
      return start != null && date.compareTo(start) >= 0 &&
          date.compareTo(progress.lastDay!) <= 0;
    });
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(context.space.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.whatshot, color: colorScheme.tertiary),
                    SizedBox(width: context.space.sm),
                    Text(
                      "Quiz Streak",
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Text(
                  "${active.where((day) => day).length}/7 days in current streak",
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.tertiary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            SizedBox(height: context.space.lg),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(7, (index) {
                final day = _weekDays[index];
                return Column(
                  children: [
                    Text(
                      day,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: context.space.sm),
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: active[index] ? colorScheme.primaryContainer : colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: colorScheme.shadow.withValues(alpha: 0.12),
                            blurRadius: 2,
                            offset: const Offset(0, 1),
                          )
                        ],
                      ),
                      child: Icon(
                        active[index] ? Icons.check : Icons.remove,
                        color: active[index] ? colorScheme.onPrimaryContainer : colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                    ),
                  ],
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}
