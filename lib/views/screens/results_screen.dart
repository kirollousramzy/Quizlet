import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_spacing.dart';
import '../../models/match_result.dart';
import '../../data/local/player_store.dart';
import '../../view_models/results_view_model.dart';
import '../../view_models/score_sync_controller.dart';
import '../widgets/voice_command_button.dart';
import '../../core/voice_commands.dart';
import '../../services/voice_service.dart';

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({
    super.key,
    required this.result,
    this.owner,
    this.isPack = false,
    this.challengeId,
    this.dailyOwnerUid,
    this.dailyDate,
    this.onSaved,
    this.viewModel,
  });

  final MatchResult result;
  final LocalPlayer? owner;
  final bool isPack;
  final String? challengeId;
  final String? dailyOwnerUid;
  final DateTime? dailyDate;
  final VoidCallback? onSaved;

  /// Replaces the view-model in tests.
  final ResultsViewModel? viewModel;

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  late final ResultsViewModel _model;

  @override
  void initState() {
    super.initState();
    _model =
        widget.viewModel ??
        ResultsViewModel(
          result: widget.result,
          owner: widget.owner,
          isPack: widget.isPack,
          challengeId: widget.challengeId,
          dailyOwnerUid: widget.dailyOwnerUid,
          dailyDate: widget.dailyDate,
          onSaved: widget.onSaved,
          sync: widget.owner == null
              ? null
              : context.read<ScoreSyncController?>(),
        );
  }

  @override
  void dispose() {
    // A view-model passed in by a test is disposed by the test.
    if (widget.viewModel == null) _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final score = ListenableBuilder(
      listenable: _model,
      builder: (context, _) {
        final saveRequest = _model.saveRequest;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: context.space.sm,
          children: [
            _ScoreCard(model: _model),
            if (saveRequest != null)
              FutureBuilder<void>(
                future: saveRequest,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Text('Saving to match history…');
                  }
                  if (snapshot.hasError) {
                    return Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: context.space.sm,
                      children: [
                        const Text('Could not save this match.'),
                        TextButton(
                          onPressed: _model.retrySave,
                          child: const Text('Retry save'),
                        ),
                      ],
                    );
                  }
                  return const Text('Saved to match history');
                },
              ),
          ],
        );
      },
    );
    final review = _AnswerReview(result: widget.result);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Results & Review'),
        actions: [
          VoiceCommandButton(
            commands: const {
              'read': ['read', 'score', 'result', 'read score'],
              'back': ['back', 'home', 'done', 'close'],
            },
            onCommand: (action) {
              if (action == 'read') {
                unawaited(
                  VoiceService.instance.speak(resultScript(widget.result)),
                );
              } else {
                Navigator.of(context).maybePop();
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(context.space.lg),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth >= 680) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: context.space.lg,
                      children: [
                        SizedBox(width: 260, child: score),
                        Expanded(child: review),
                      ],
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: context.space.lg,
                    children: [score, review],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard({required this.model});

  final ResultsViewModel model;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ink = colors.onPrimaryContainer;
    final result = model.result;
    final correct = model.correctCount;
    final totalSeconds = model.totalSeconds;
    final isSolo = model.isSolo;

    return Card(
      margin: EdgeInsets.zero,
      color: colors.primaryContainer,
      child: Padding(
        padding: EdgeInsets.all(context.space.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: context.space.md,
          children: [
            Row(
              spacing: context.space.md,
              children: [
                CircleAvatar(
                  backgroundColor: colors.primary,
                  foregroundColor: colors.onPrimary,
                  child: const Icon(Icons.emoji_events_outlined),
                ),
                Expanded(
                  child: Text(
                    result.isSample
                        ? 'Sample round'
                        : isSolo
                        ? 'Solo round'
                        : 'Pass-and-play',
                    style: theme.textTheme.titleMedium?.copyWith(color: ink),
                  ),
                ),
              ],
            ),
            Text(
              '${result.category} · ${result.difficulty}',
              style: theme.textTheme.bodyMedium?.copyWith(color: ink),
            ),
            Text(
              isSolo ? 'Final score' : 'Player scores',
              style: theme.textTheme.labelLarge?.copyWith(color: ink),
            ),
            if (isSolo)
              Text(
                '${result.players.single.score} pts',
                style: theme.textTheme.displaySmall?.copyWith(color: ink),
              )
            else
              for (final player in result.players)
                Row(
                  spacing: context.space.sm,
                  children: [
                    Expanded(
                      child: Text(
                        player.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: ink,
                        ),
                      ),
                    ),
                    Text(
                      '${player.score} pts',
                      style: theme.textTheme.titleMedium?.copyWith(color: ink),
                    ),
                  ],
                ),
            LinearProgressIndicator(
              value: model.accuracy,
              color: colors.primary,
              backgroundColor: colors.surface,
              borderRadius: const BorderRadius.all(Radius.circular(8)),
              semanticsLabel:
                  '$correct of ${result.answers.length} answers correct',
            ),
            Wrap(
              spacing: context.space.lg,
              runSpacing: context.space.xs,
              children: [
                Text(
                  '$correct of ${result.answers.length} correct',
                  style: theme.textTheme.bodyMedium?.copyWith(color: ink),
                ),
                Text(
                  '${totalSeconds}s total',
                  style: theme.textTheme.bodyMedium?.copyWith(color: ink),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AnswerReview extends StatelessWidget {
  const _AnswerReview({required this.result});

  final MatchResult result;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.space.md,
      children: [
        Text('Answer review', style: Theme.of(context).textTheme.titleLarge),
        for (var index = 0; index < result.answers.length; index++)
          _ReviewCard(
            number: index + 1,
            answer: result.answers[index],
            playerName: result.players.length > 1
                ? result.players[result.answers[index].playerIndex].name
                : null,
          ),
      ],
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.number,
    required this.answer,
    this.playerName,
  });

  final int number;
  final MatchAnswer answer;
  final String? playerName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (icon, background, foreground) = switch (answer.outcome) {
      AnswerOutcome.correct => (
        Icons.check_circle_outline,
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
      AnswerOutcome.incorrect => (
        Icons.cancel_outlined,
        colors.errorContainer,
        colors.onErrorContainer,
      ),
      AnswerOutcome.skipped => (
        Icons.skip_next,
        colors.surfaceContainerHighest,
        colors.onSurface,
      ),
      AnswerOutcome.timedOut => (
        Icons.schedule,
        colors.surfaceContainerHighest,
        colors.onSurface,
      ),
    };

    return Card(
      margin: EdgeInsets.zero,
      color: colors.surfaceContainerLow,
      child: Padding(
        padding: EdgeInsets.all(context.space.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: context.space.sm,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: context.space.md,
              runSpacing: context.space.xs,
              children: [
                Chip(
                  backgroundColor: background,
                  side: BorderSide.none,
                  avatar: Icon(icon, size: 16, color: foreground),
                  label: Text(answer.outcome.label),
                  labelStyle: theme.textTheme.labelMedium?.copyWith(
                    color: foreground,
                  ),
                ),
                Text(
                  '${answer.seconds}s taken',
                  style: theme.textTheme.labelMedium,
                ),
                if (playerName != null)
                  Text(playerName!, style: theme.textTheme.labelMedium),
              ],
            ),
            Text(
              '$number. ${answer.question}',
              style: theme.textTheme.titleMedium,
            ),
            Text('Answer given: ${answer.selectedAnswer ?? 'No answer'}'),
            Text('Correct answer: ${answer.correctAnswer}'),
          ],
        ),
      ),
    );
  }
}
