import 'package:flutter/material.dart';

import '../../core/app_spacing.dart';
import '../../view_models/challenge_details_view_model.dart';
import '../../data/firebase/challenge_store.dart';
import 'question_screen.dart';

class ChallengeDetailsScreen extends StatefulWidget {
  const ChallengeDetailsScreen({
    super.key,
    required this.id,
    required this.uid,
    this.viewModel,
  });

  final String id;
  final String uid;

  /// Replaces the view-model in tests.
  final ChallengeDetailsViewModel? viewModel;

  @override
  State<ChallengeDetailsScreen> createState() => _ChallengeDetailsScreenState();
}

class _ChallengeDetailsScreenState extends State<ChallengeDetailsScreen> {
  late final _model =
      widget.viewModel ??
      ChallengeDetailsViewModel(id: widget.id, uid: widget.uid);

  @override
  void dispose() {
    // A view-model passed in by a test is disposed by the test.
    if (widget.viewModel == null) _model.dispose();
    super.dispose();
  }

  Future<void> _play(FriendChallenge challenge) async {
    _model.setPlaying(true);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => QuestionScreen(
          settings: challenge.settings,
          challengeId: challenge.id,
          loadQuestions: (_) => _model.loadQuestions(),
          onSaved: _model.refreshPending,
        ),
      ),
    );
    if (mounted) _model.setPlaying(false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Friend challenge')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 660),
            child: StreamBuilder<FriendChallenge?>(
              stream: _model.challenge,
              builder: (context, snapshot) {
                final challenge = snapshot.data;
                if (snapshot.hasError) {
                  return const Text('Could not open this challenge.');
                }
                if (challenge == null) {
                  return snapshot.connectionState == ConnectionState.waiting
                      ? const CircularProgressIndicator()
                      : const Text('Challenge unavailable.');
                }
                return ListView(
                  padding: EdgeInsets.all(context.space.lg),
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        challenge.category,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      subtitle: Text(
                        '${challenge.questionCount} questions · ${challenge.difficulty}',
                      ),
                    ),
                    StreamBuilder<Map<String, int>>(
                      stream: _model.scores,
                      builder: (context, snapshot) {
                        final scores = snapshot.data;
                        if (snapshot.hasError) {
                          return const Text('Could not load challenge scores.');
                        }
                        if (scores == null) {
                          return const LinearProgressIndicator();
                        }
                        return ListenableBuilder(
                          listenable: _model,
                          builder: (context, _) => FutureBuilder<bool>(
                            future: _model.pending,
                            builder: (context, pending) =>
                                _scoreCard(challenge, scores, pending),
                          ),
                        );
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _scoreCard(
    FriendChallenge challenge,
    Map<String, int> scores,
    AsyncSnapshot<bool> pending,
  ) {
    final (:yours, :theirs) = _model.scoresFor(challenge, scores);
    return Card(
      child: Padding(
        padding: EdgeInsets.all(context.space.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: context.space.md,
          children: [
            Text('Your score: ${yours ?? 'Waiting'}'),
            Text('Friend’s score: ${theirs ?? 'Waiting'}'),
            if (yours != null && theirs != null)
              Text(_model.outcome(yours, theirs))
            else if (pending.data == true)
              const Text('Your score is waiting to sync.')
            else if (yours != null)
              const Text('Waiting for your friend to finish.')
            else
              FilledButton(
                onPressed: pending.data == false && !_model.playing
                    ? () => _play(challenge)
                    : null,
                child: const Text('Play challenge'),
              ),
            if (pending.hasError)
              const Text('Could not check your saved attempt.'),
          ],
        ),
      ),
    );
  }
}
