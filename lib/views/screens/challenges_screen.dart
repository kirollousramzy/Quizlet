import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_spacing.dart';
import '../widgets/two_pane.dart';
import 'challenge_details_screen.dart';
import '../../models/friend_challenge.dart';
import '../../view_models/challenges_view_model.dart';
import '../../view_models/score_sync_controller.dart';
import '../widgets/voice_command_button.dart';
import 'game_setup_screen.dart';

class ChallengesScreen extends StatefulWidget {
  const ChallengesScreen({super.key, required this.uid, this.viewModel});

  final String uid;

  /// Replaces the view-model in tests.
  final ChallengesViewModel? viewModel;

  @override
  State<ChallengesScreen> createState() => _ChallengesScreenState();
}

class _ChallengesScreenState extends State<ChallengesScreen> {
  late final _model = widget.viewModel ?? ChallengesViewModel(widget.uid);

  @override
  void dispose() {
    // A view-model passed in by a test is disposed by the test.
    if (widget.viewModel == null) _model.dispose();
    super.dispose();
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _copyCode() async {
    final enabled = await _model.enableFriendCode();
    if (!mounted) return;
    if (!enabled) {
      _message('Could not copy your friend code. Try again online.');
      return;
    }
    await Clipboard.setData(ClipboardData(text: widget.uid));
    if (mounted) _message('Friend code copied.');
  }

  Future<void> _newChallenge() async {
    final form = GlobalKey<FormState>();
    var code = '';
    final friend = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Challenge a friend'),
        content: Form(
          key: form,
          child: TextFormField(
            decoration: const InputDecoration(labelText: 'Friend code'),
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (value) => code = value.trim(),
            validator: (_) => _model.validateFriendCode(code),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(dialogContext, code);
              }
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (!mounted || friend == null) return;
    final settings = await Navigator.of(context).push<GameSettings>(
      MaterialPageRoute(
        builder: (routeContext) => GameSetupScreen(
          challengeSetup: true,
          onStart: (settings) => Navigator.pop(routeContext, settings),
        ),
      ),
    );
    if (!mounted || settings == null) return;
    final message = await _model.send(friend, settings);
    if (!mounted) return;
    _message(message);
    // Keeps trying to upload a challenge that was sent offline.
    context.read<ScoreSyncController?>()?.sync();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Friend challenges'),
        actions: [
          VoiceCommandButton(
            commands: const {
              'new': ['new challenge', 'new', 'challenge'],
              'received': ['received'],
              'sent': ['sent'],
            },
            onCommand: (action) => action == 'new'
                ? _newChallenge()
                : _model.selectSent(action == 'sent'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: ListenableBuilder(
              listenable: _model,
              builder: (context, _) => StreamBuilder<List<FriendChallenge>>(
                stream: _model.inbox,
                builder: (context, snapshot) =>
                    _buildList(context, snapshot),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildList(
    BuildContext context,
    AsyncSnapshot<List<FriendChallenge>> snapshot,
  ) {
    final busy = _model.busy;
    final sent = _model.showSent;
    final challenges = _model.visible(snapshot.data ?? const []);
    return ListView(
      padding: EdgeInsets.all(context.space.lg),
      children: [
        TwoPane(first: [
        Wrap(
          spacing: context.space.sm,
          runSpacing: context.space.sm,
          children: [
            FilledButton.icon(
              onPressed: busy ? null : _newChallenge,
              icon: const Icon(Icons.add),
              label: const Text('New challenge'),
            ),
            OutlinedButton.icon(
              onPressed: busy ? null : _copyCode,
              icon: const Icon(Icons.copy),
              label: const Text('Copy my friend code'),
            ),
          ],
        ),
        SizedBox(height: context.space.md),
        const Text('To challenge someone, ask them for their friend code.'),
        ], second: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Received')),
            ButtonSegment(value: true, label: Text('Sent')),
          ],
          selected: {sent},
          onSelectionChanged: (value) => _model.selectSent(value.first),
        ),
        SizedBox(height: context.space.lg),
        if (busy) const LinearProgressIndicator(),
        if (snapshot.hasError) ...[
          const Text('Could not load challenges.'),
          TextButton(onPressed: _model.retry, child: const Text('Retry')),
        ] else if (!snapshot.hasData)
          const Center(child: CircularProgressIndicator())
        else if (challenges.isEmpty)
          Text(sent ? 'No challenges sent yet.' : 'No challenges received yet.')
        else
          for (final challenge in challenges)
            Card(
              child: ListTile(
                title: Text(challenge.category),
                subtitle: Text(
                  '${challenge.questionCount} questions · ${challenge.difficulty}'
                  '${challenge.status.label}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: challenge.status != ChallengeStatus.sent ? null : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ChallengeDetailsScreen(
                      id: challenge.id,
                      uid: widget.uid,
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ],
    );
  }
}
