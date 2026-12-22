import 'package:flutter/material.dart';

import '../../core/app_spacing.dart';
import '../../repositories/leaderboard_repository.dart';
import '../../view_models/leaderboard_view_model.dart';

class LeaderboardCard extends StatelessWidget {
  const LeaderboardCard({super.key, required this.board, this.nickname});

  final LeaderboardViewModel board;
  final String? nickname;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: EdgeInsets.all(context.space.lg),
        child: ListenableBuilder(
          listenable: board,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: context.space.md,
            children: [
              Row(
                children: [
                  Icon(Icons.leaderboard, color: theme.colorScheme.primary),
                  SizedBox(width: context.space.sm),
                  Expanded(
                    child: Text(
                      'Leaderboard',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (board.uid != null)
                    IconButton(
                      tooltip: 'Refresh leaderboard',
                      icon: const Icon(Icons.refresh),
                      onPressed: board.loading ? null : board.refresh,
                    ),
                ],
              ),
              if (board.uid == null)
                const Text('Sign in with an account to see the rankings.')
              else ...[
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Global')),
                    ButtonSegment(value: true, label: Text('Weekly')),
                  ],
                  selected: {board.weekly},
                  onSelectionChanged: (value) => board.select(value.single),
                ),
                Text(
                  board.weekly
                      ? 'Best solo or daily round since Monday at midnight, Cairo time'
                      : 'Total points from all solo and daily rounds',
                  style: theme.textTheme.bodySmall,
                ),
                if (board.loading)
                  // Keep the card's height while switching lists at the bottom of Profile.
                  Stack(
                    children: [
                      if (board.players.isNotEmpty)
                        Opacity(opacity: 0, child: _rows(context)),
                      const LinearProgressIndicator(),
                    ],
                  )
                else if (board.failed)
                  const Text(
                    'Could not load rankings. Check your connection and refresh.',
                  )
                else if (board.players.isEmpty)
                  Text(
                    board.weekly
                        ? 'No scores this week yet.'
                        : 'No scores yet.',
                  )
                else
                  _rows(context),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _rows(BuildContext context) {
    return Column(
      children: [
        for (final (index, player) in board.players.indexed) ...[
          if (index == LeaderboardRepository.limit)
            const Divider(height: 20, thickness: 2)
          else if (index > 0)
            const Divider(height: 1),
          _row(context, player),
        ],
      ],
    );
  }

  Widget _row(BuildContext context, RankedPlayer player) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final format = MaterialLocalizations.of(context);
    final mine = player.uid == board.uid;
    final name = mine ? nickname ?? player.name : player.name;
    return ColoredBox(
      color: mine ? colors.primaryContainer : colors.surfaceContainerLow,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: context.space.sm, horizontal: context.space.sm),
        child: Row(
          spacing: context.space.sm,
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: player.rank <= 3
                  ? colors.tertiaryContainer
                  : colors.surfaceContainerHighest,
              foregroundColor: player.rank <= 3
                  ? colors.onTertiaryContainer
                  : colors.onSurfaceVariant,
              child: FittedBox(
                child: Text(
                  '${player.rank}',
                  style: theme.textTheme.labelLarge,
                ),
              ),
            ),
            Expanded(
              child: Text(
                mine ? '$name (You)' : name,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: mine ? FontWeight.bold : FontWeight.normal,
                  color: mine ? colors.onPrimaryContainer : colors.onSurface,
                ),
              ),
            ),
            Text(
              '${format.formatDecimal(player.points)} pts',
              style: theme.textTheme.labelLarge?.copyWith(
                color: mine ? colors.onPrimaryContainer : colors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
