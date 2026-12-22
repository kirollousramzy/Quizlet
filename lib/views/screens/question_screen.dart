import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_spacing.dart';
import '../../models/game_settings.dart';
import '../../data/local/player_store.dart';
import '../../view_models/profile_view_model.dart';
import '../../view_models/question_view_model.dart';
import 'results_screen.dart';
import '../../models/trivia_question.dart';
import '../widgets/voice_command_button.dart';
import '../../core/voice_commands.dart';
import '../../services/voice_service.dart';

class QuestionScreen extends StatefulWidget {
  const QuestionScreen({
    super.key,
    required this.settings,
    this.loadQuestions,
    this.challengeId,
    this.dailyOwnerUid,
    this.dailyDate,
    this.onSaved,
    this.viewModel,
  }) : assert(challengeId == null || loadQuestions != null),
       assert((dailyOwnerUid == null) == (dailyDate == null));

  final GameSettings settings;
  final Future<List<TriviaQuestion>> Function(GameSettings)? loadQuestions;
  final String? challengeId;
  final String? dailyOwnerUid;
  final DateTime? dailyDate;
  final VoidCallback? onSaved;

  /// Replaces the view-model in tests.
  final QuestionViewModel? viewModel;

  @override
  State<QuestionScreen> createState() => _QuestionScreenState();
}

class _QuestionScreenState extends State<QuestionScreen> {
  final _scroll = ScrollController();
  late final LocalPlayer _owner;
  late final _model =
      widget.viewModel ??
      QuestionViewModel(
        settings: widget.settings,
        loadQuestions: widget.loadQuestions,
        challengeId: widget.challengeId,
      );

  @override
  void initState() {
    super.initState();
    _owner = context.read<ProfileViewModel>().player!;
    _model
      ..onQuestionStarted = _readQuestionIfEnabled
      ..onQuestionEnded = _stopReading;
    unawaited(_model.load());
  }

  @override
  void dispose() {
    final voice = VoiceService.instance;
    unawaited(voice.stopSpeaking());
    if (voice.isListening) {
      // Stop after this frame so the app bar is not rebuilt while closing.
      scheduleMicrotask(() => unawaited(voice.stopListening()));
    }
    _model
      ..onQuestionStarted = null
      ..onQuestionEnded = null;
    // A view-model passed in by a test is disposed by the test.
    if (widget.viewModel == null) _model.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _answer(String? answer) => _model.answer(answer);

  void _skipQuestion() => _model.skip();

  void _stopReading() => unawaited(VoiceService.instance.stopSpeaking());

  void _nextQuestion() {
    final result = _model.next();
    if (result == null) {
      if (_scroll.hasClients) _scroll.jumpTo(0);
      return;
    }
    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (_) => ResultsScreen(
          result: result,
          owner: _owner,
          isPack: _model.isPack,
          challengeId: widget.challengeId,
          dailyOwnerUid: widget.dailyOwnerUid,
          dailyDate: widget.dailyDate,
          onSaved: widget.onSaved,
        ),
      ),
    );
  }

  void _readQuestion() {
    if (_model.questions.isEmpty) return;
    unawaited(
      VoiceService.instance.speak(
        questionScript(
          _model.question,
          number: _model.index + 1,
          hidden: _model.hiddenAnswers,
        ),
      ),
    );
  }

  void _readQuestionIfEnabled() {
    if (VoiceService.instance.readAloud) _readQuestion();
  }

  /// Answers the question with what the player said, such as "B",
  /// "option B" or the answer text. Returns false if it was not an answer.
  bool _answerByVoice(String heard) {
    if (_model.questions.isEmpty || _model.answered) return false;
    final answers = _model.question.answers;
    final index = parseVoiceAnswer(heard, answers);
    if (index == null) return false;
    final answer = answers[index];
    if (_model.hiddenAnswers.contains(answer)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Option ${answerLetter(index)} was removed by 50/50.'),
        ),
      );
      return true;
    }
    _answer(answer);
    return true;
  }

  void _voiceCommand(String action) {
    if (_model.questions.isEmpty) return;
    switch (action) {
      case 'fiftyFifty' when _model.canUseFiftyFifty:
        _model.useFiftyFifty();
      case 'skip' when _model.canSkip:
        _skipQuestion();
      case 'next' when _model.answered:
        _nextQuestion();
      case 'repeat':
        _readQuestion();
      default:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('That can’t be done right now.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Question'),
        actions: [
          ReadAloudButton(onEnabled: _readQuestion),
          VoiceCommandButton(
            tooltip: 'Answer by voice',
            onHeard: _answerByVoice,
            commands: const {
              'fiftyFifty': ['fifty fifty', '50 50', 'half'],
              'skip': ['skip'],
              'next': ['next', 'next question', 'continue', 'finish'],
              'repeat': ['repeat', 'read', 'again'],
            },
            onCommand: _voiceCommand,
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide =
                constraints.maxWidth >= 600 ||
                MediaQuery.orientationOf(context) == Orientation.landscape;
            return SingleChildScrollView(
              controller: _scroll,
              padding: EdgeInsets.all(context.space.lg),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: ListenableBuilder(
                    listenable: _model,
                    builder: (context, _) {
                      final error = _model.error;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: context.space.lg,
                        children: [
                          if (error != null) ...[
                            Text(error),
                            FilledButton(
                              onPressed: _model.retry,
                              child: const Text('Try again'),
                            ),
                            if (widget.loadQuestions == null)
                              OutlinedButton(
                                onPressed: _model.playSamples,
                                child: const Text(
                                  'Play a 5-question sample round',
                                ),
                              ),
                          ] else if (_model.questions.isEmpty) ...[
                            const Center(child: CircularProgressIndicator()),
                            const Text(
                              'Loading questions…',
                              textAlign: TextAlign.center,
                            ),
                          ] else
                            ..._buildQuestion(theme, wide),
                        ],
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildQuestion(ThemeData theme, bool wide) {
    final colors = theme.colorScheme;
    final model = _model;
    final question = model.question;
    final players = model.players;
    final options = [
      for (var index = 0; index < question.answers.length; index++)
        if (!model.hiddenAnswers.contains(question.answers[index]))
          _buildAnswer(theme, index),
    ];

    return [
      Wrap(
        spacing: context.space.lg,
        runSpacing: context.space.sm,
        children: [
          Text('Question ${model.index + 1} of ${model.questions.length}'),
          if (players.length > 1) Text('${players[model.player]}’s turn'),
          Text('Score ${model.score}'),
          if (model.streak > 1) Text('Streak ${model.streak}'),
          Text('${model.secondsLeft}s left'),
        ],
      ),
      LinearProgressIndicator(
        value: model.secondsLeft / QuestionViewModel.questionSeconds,
        semanticsLabel: 'Time left',
      ),
      Card(
        margin: EdgeInsets.zero,
        color: colors.primaryContainer,
        child: Padding(
          padding: EdgeInsets.all(context.space.lg),
          child: Text(
            question.text,
            style: theme.textTheme.titleLarge?.copyWith(
              color: colors.onPrimaryContainer,
            ),
          ),
        ),
      ),
      if (wide)
        for (var index = 0; index < options.length; index += 2)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: context.space.md,
            children: [
              Expanded(child: options[index]),
              Expanded(
                child: index + 1 < options.length
                    ? options[index + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          )
      else
        ...options,
      if (model.answered) ...[
        Text(
          '${model.feedback} · Correct answer: ${question.correctAnswer}',
          style: theme.textTheme.bodyLarge,
          semanticsLabel:
              '${model.feedback}. Correct answer: ${question.correctAnswer}',
        ),
        FilledButton(
          onPressed: _nextQuestion,
          child: Text(model.isLastQuestion ? 'Finish round' : 'Next question'),
        ),
      ] else
        Wrap(
          spacing: context.space.md,
          children: [
            OutlinedButton(
              onPressed: model.canUseFiftyFifty ? model.useFiftyFifty : null,
              child: const Text('50/50'),
            ),
            OutlinedButton(
              onPressed: model.canSkip ? _skipQuestion : null,
              child: const Text('Skip'),
            ),
          ],
        ),
      Text(model.sourceLabel, style: theme.textTheme.bodySmall),
    ];
  }

  Widget _buildAnswer(ThemeData theme, int index) {
    final question = _model.question;
    final answer = question.answers[index];
    final answered = _model.answered;
    final correct = answered && answer == question.correctAnswer;
    final wrong = answered && answer == _model.selectedAnswer && !correct;
    final colors = theme.colorScheme;

    return OutlinedButton(
      onPressed: answered ? null : () => _answer(answer),
      style: OutlinedButton.styleFrom(
        alignment: Alignment.centerLeft,
        minimumSize: const Size.fromHeight(52),
        padding: EdgeInsets.symmetric(horizontal: context.space.lg, vertical: context.space.md),
        disabledForegroundColor: correct
            ? colors.onSecondaryContainer
            : wrong
            ? colors.onErrorContainer
            : colors.onSurface,
        disabledBackgroundColor: correct
            ? colors.secondaryContainer
            : wrong
            ? colors.errorContainer
            : null,
      ),
      child: Text('${String.fromCharCode(65 + index)}. $answer'),
    );
  }
}
