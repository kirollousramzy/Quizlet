import 'package:flutter/material.dart';

import '../../core/app_spacing.dart';
import '../../view_models/question_pack_editor_view_model.dart';
import '../../data/local/question_pack_store.dart';
import '../../models/trivia_question.dart';

class QuestionPackEditor extends StatefulWidget {
  const QuestionPackEditor({
    super.key,
    required this.ownerUid,
    this.pack,
    this.viewModel,
  });

  final String ownerUid;
  final QuestionPack? pack;

  /// Replaces the view-model in tests.
  final QuestionPackEditorViewModel? viewModel;

  @override
  State<QuestionPackEditor> createState() => _QuestionPackEditorState();
}

class _QuestionPackEditorState extends State<QuestionPackEditor> {
  final _form = GlobalKey<FormState>();
  late final _model =
      widget.viewModel ??
      QuestionPackEditorViewModel(ownerUid: widget.ownerUid, pack: widget.pack);
  late final _title = TextEditingController(text: _model.pack?.title);

  @override
  void dispose() {
    _title.dispose();
    // A view-model passed in by a test is disposed by the test.
    if (widget.viewModel == null) _model.dispose();
    super.dispose();
  }

  Future<void> _editQuestion([int? index]) async {
    FocusScope.of(context).unfocus();
    final question = await showDialog<TriviaQuestion>(
      context: context,
      builder: (_) => _PackQuestionDialog(
        question: index == null ? null : _model.questions[index],
      ),
    );
    if (!mounted || question == null) return;
    _model.putQuestion(question, index: index);
  }

  Future<void> _save() async {
    if (_model.saving || !_form.currentState!.validate()) return;
    final saved = await _model.save(_title.text);
    if (saved && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_model.isNew ? 'New pack' : 'Edit pack'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListenableBuilder(
              listenable: _model,
              builder: (context, _) => _buildForm(theme),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(ThemeData theme) {
    final saving = _model.saving;
    final questions = _model.questions;
    return Form(
              key: _form,
              child: ListView(
                padding: EdgeInsets.all(context.space.lg),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  TextFormField(
                    controller: _title,
                    readOnly: saving,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Pack title'),
                    validator: QuestionPackEditorViewModel.validateTitle,
                  ),
                  SizedBox(height: context.space.lg),
                  Text(
                    _model.countLabel,
                    style: theme.textTheme.titleMedium,
                  ),
                  SizedBox(height: context.space.sm),
                  for (var i = 0; i < questions.length; i++)
                    Card(
                      child: ListTile(
                        title: Text(questions[i].text),
                        subtitle: Text(
                          'Correct: ${questions[i].correctAnswer}',
                        ),
                        onTap: saving ? null : () => _editQuestion(i),
                        trailing: IconButton(
                          tooltip: 'Remove question ${i + 1}',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: saving
                              ? null
                              : () => _model.removeQuestion(i),
                        ),
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: _model.canAddMore
                        ? () => _editQuestion()
                        : null,
                    icon: const Icon(Icons.add),
                    label: const Text('Add question'),
                  ),
                  if (_model.error case final String message)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: context.space.sm),
                      child: Text(
                        message,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  SizedBox(height: context.space.sm),
                  FilledButton(
                    onPressed: saving ? null : _save,
                    child: Text(saving ? 'Saving…' : 'Save pack'),
                  ),
                ],
              ),
            );
  }
}

class _PackQuestionDialog extends StatefulWidget {
  const _PackQuestionDialog({this.question});

  final TriviaQuestion? question;

  @override
  State<_PackQuestionDialog> createState() => _PackQuestionDialogState();
}

class _PackQuestionDialogState extends State<_PackQuestionDialog> {
  final _form = GlobalKey<FormState>();
  late final _text = TextEditingController(text: widget.question?.text);
  late final _answers = [
    for (var i = 0; i < 4; i++)
      TextEditingController(text: widget.question?.answers[i]),
  ];
  late int? _correct = widget.question?.answers.indexOf(
    widget.question!.correctAnswer,
  );

  @override
  void dispose() {
    _text.dispose();
    for (final answer in _answers) {
      answer.dispose();
    }
    super.dispose();
  }

  String _letter(int index) => String.fromCharCode('A'.codeUnitAt(0) + index);

  void _saveQuestion() {
    if (!_form.currentState!.validate()) return;
    final answers = _answers
        .map((controller) => controller.text.trim())
        .toList();
    Navigator.of(context).pop(
      TriviaQuestion(
        text: _text.text.trim(),
        answers: answers,
        correctAnswer: answers[_correct!],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.question == null ? 'Add question' : 'Edit question'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: context.space.md,
          children: [
            TextFormField(
              controller: _text,
              decoration: const InputDecoration(labelText: 'Question'),
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter a question.'
                  : null,
            ),
            for (var i = 0; i < _answers.length; i++)
              TextFormField(
                controller: _answers[i],
                decoration: InputDecoration(labelText: 'Answer ${_letter(i)}'),
                textInputAction: TextInputAction.next,
                validator: (value) {
                  final text = value?.trim().toLowerCase() ?? '';
                  if (text.isEmpty) return 'Enter an answer.';
                  final matches = _answers.where(
                    (answer) => answer.text.trim().toLowerCase() == text,
                  );
                  return matches.length > 1
                      ? 'Answers must be different.'
                      : null;
                },
              ),
            DropdownButtonFormField<int>(
              initialValue: _correct,
              decoration: const InputDecoration(labelText: 'Correct answer'),
              items: [
                for (var i = 0; i < _answers.length; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text('Answer ${_letter(i)}'),
                  ),
              ],
              onChanged: (value) => _correct = value,
              validator: (value) =>
                  value == null ? 'Choose the correct answer.' : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saveQuestion,
          child: const Text('Save question'),
        ),
      ],
    );
  }
}
