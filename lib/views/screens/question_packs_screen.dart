import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_spacing.dart';
import '../widgets/two_pane.dart';
import '../../models/game_settings.dart';
import 'question_pack_editor.dart';
import '../../view_models/question_packs_view_model.dart';
import '../widgets/voice_command_button.dart';
import 'question_screen.dart';
import '../../view_models/score_sync_controller.dart';

class QuestionPacksScreen extends StatefulWidget {
  const QuestionPacksScreen({
    super.key,
    required this.ownerUid,
    required this.canShare,
    this.viewModel,
  });

  final String ownerUid;
  final bool canShare;

  /// Replaces the view-model in tests.
  final QuestionPacksViewModel? viewModel;

  @override
  State<QuestionPacksScreen> createState() => _QuestionPacksScreenState();
}

class _QuestionPacksScreenState extends State<QuestionPacksScreen> {
  late final _model =
      widget.viewModel ??
      QuestionPacksViewModel(
        ownerUid: widget.ownerUid,
        canShare: widget.canShare,
      );

  @override
  void dispose() {
    // A view-model passed in by a test is disposed by the test.
    if (widget.viewModel == null) _model.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(
    Future<void> Function() action, {
    required String failureMessage,
  }) async {
    final error = await _model.run(action, failureMessage: failureMessage);
    if (error != null && mounted) _showMessage(error);
  }

  Future<void> _edit([int? id]) => _run(() async {
    final pack = id == null ? null : await _model.loadPack(id);
    if (!mounted) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            QuestionPackEditor(ownerUid: widget.ownerUid, pack: pack),
      ),
    );
    if (saved == true) _model.refresh();
  }, failureMessage: 'Could not open the pack editor. Try again.');

  Future<void> _play(int id) => _run(() async {
    final pack = await _model.loadPack(id);
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => QuestionScreen(
          settings: GameSettings(
            category: pack.title,
            difficulty: 'Custom pack',
            questionCount: pack.questions.length,
            playerNames: const [],
          ),
          loadQuestions: (_) async => pack.questions,
        ),
      ),
    );
  }, failureMessage: 'Could not play this pack. Try again.');

  Future<void> _share(int id) => _run(
    () async {
      final (:code, :online) = await _model.publish(id);
      if (!mounted) return;
      // Keeps trying to upload a pack that was shared offline.
      if (!online) context.read<ScoreSyncController?>()?.sync();
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Share pack'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: context.space.md,
            children: [
              Text(
                online
                    ? 'A signed-in player can import a copy with this code.'
                    : 'This code will work once you are back online.',
              ),
              SelectableText(code),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Done'),
            ),
            FilledButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: code));
                if (!dialogContext.mounted || !mounted) return;
                Navigator.of(dialogContext).pop();
                _showMessage('Pack code copied.');
              },
              child: const Text('Copy code'),
            ),
          ],
        ),
      );
    },
    failureMessage:
        'Could not share the pack. Check your connection and try again.',
  );

  Future<void> _import() async {
    if (!_model.canShare) {
      _showMessage('Sign in with an account to import shared packs.');
      return;
    }
    final form = GlobalKey<FormState>();
    var packCode = '';
    final code = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        void submit() {
          if (form.currentState!.validate()) {
            Navigator.of(dialogContext).pop(packCode.trim());
          }
        }

        return AlertDialog(
          title: const Text('Import pack'),
          content: Form(
            key: form,
            child: TextFormField(
              decoration: const InputDecoration(labelText: 'Pack code'),
              autofocus: true,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (value) => packCode = value,
              onFieldSubmitted: (_) => submit(),
              validator: QuestionPacksViewModel.validateCode,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(onPressed: submit, child: const Text('Import')),
          ],
        );
      },
    );
    if (!mounted || code == null) return;
    await _run(() async {
      await _model.importPack(code);
      if (mounted) _showMessage('Pack imported.');
    }, failureMessage:
        'Could not import the pack. Check your connection and try again.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Question packs'),
        actions: [
          VoiceCommandButton(
            commands: const {
              'new': ['new pack', 'new', 'create'],
              'import': ['import pack', 'import'],
            },
            onCommand: (action) => action == 'new' ? _edit() : _import(),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: ListenableBuilder(
              listenable: _model,
              builder: (context, _) => FutureBuilder<List<PackSummary>>(
                future: _model.packs,
                builder: _buildList,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildList(
    BuildContext context,
    AsyncSnapshot<List<PackSummary>> snapshot,
  ) {
    final busy = _model.busy;
    final packs = snapshot.data;
    return ListView(
      padding: EdgeInsets.all(context.space.lg),
      children: [
        TwoPane(first: [
        Wrap(
          spacing: context.space.md,
          runSpacing: context.space.sm,
          children: [
            FilledButton.icon(
              onPressed: busy ? null : () => _edit(),
              icon: const Icon(Icons.add),
              label: const Text('New pack'),
            ),
            OutlinedButton.icon(
              onPressed: busy ? null : _import,
              icon: const Icon(Icons.download_outlined),
              label: const Text('Import pack'),
            ),
          ],
        ),
        ], second: [
        if (busy) const LinearProgressIndicator(),
        if (snapshot.hasError) ...[
          const Text('Could not load your packs.'),
          TextButton(onPressed: _model.refresh, child: const Text('Retry')),
        ] else if (packs == null)
          const Center(child: CircularProgressIndicator())
        else if (packs.isEmpty)
          const Text('No packs yet.')
        else
          for (final pack in packs)
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    leading: const Icon(Icons.layers_outlined),
                    title: Text(pack.title),
                    subtitle: Text('${pack.questionCount} questions'),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(context.space.sm, 0, context.space.sm, context.space.xs),
                    child: Wrap(
                      children: [
                        TextButton(
                          onPressed: busy ? null : () => _play(pack.id),
                          child: const Text('Play'),
                        ),
                        TextButton(
                          onPressed: busy ? null : () => _edit(pack.id),
                          child: const Text('Edit'),
                        ),
                        TextButton(
                          onPressed: busy ? null : () => _share(pack.id),
                          child: const Text('Share'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ]),
      ],
    );
  }
}
