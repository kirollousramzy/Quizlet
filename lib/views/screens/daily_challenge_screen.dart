import 'package:flutter/material.dart';

import '../../core/app_spacing.dart';
import '../widgets/two_pane.dart';
import '../../view_models/daily_challenge_view_model.dart';
import '../../models/daily_progress.dart';
import '../widgets/voice_command_button.dart';
import 'question_screen.dart';

class DailyChallengeScreen extends StatefulWidget {
  const DailyChallengeScreen({super.key, required this.uid, this.viewModel});

  final String uid;

  /// Replaces the view-model in tests.
  final DailyChallengeViewModel? viewModel;

  @override
  State<DailyChallengeScreen> createState() => _DailyChallengeScreenState();
}

class _DailyChallengeScreenState extends State<DailyChallengeScreen> {
  late final _model =
      widget.viewModel ?? DailyChallengeViewModel(uid: widget.uid);

  @override
  void dispose() {
    // A view-model passed in by a test is disposed by the test.
    if (widget.viewModel == null) _model.dispose();
    super.dispose();
  }

  Future<void> _playByVoice() async {
    if (!_model.playedToday(await _model.progress) && mounted) _play();
  }

  void _play() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QuestionScreen(
          settings: _model.settings,
          dailyOwnerUid: widget.uid,
          dailyDate: _model.now,
          onSaved: _model.refresh,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily challenge'),
        actions: [
          VoiceCommandButton(
            commands: const {
              'play': ['play', 'start', 'go'],
            },
            onCommand: (_) => _playByVoice(),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: ListenableBuilder(
              listenable: _model,
              builder: (context, _) => ListView(
                padding: EdgeInsets.all(context.space.lg),
                children: [
                  TwoPane(first: [
                  Text(
                    _model.category.value,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  SizedBox(height: context.space.sm),
                  const Text('${DailyChallengeViewModel.questionCount} questions'),
                  ], second: [
                  FutureBuilder<DailyProgress>(
                    future: _model.progress,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return TextButton(
                          onPressed: _model.refresh,
                          child: const Text('Retry loading today’s challenge'),
                        );
                      }
                      final progress = snapshot.data;
                      if (progress == null) {
                        return const LinearProgressIndicator();
                      }
                      if (_model.playedToday(progress)) {
                        return const Text('You finished today’s challenge.');
                      }
                      return FilledButton(
                        onPressed: _play,
                        child: const Text('Play today’s challenge'),
                      );
                    },
                  ),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
