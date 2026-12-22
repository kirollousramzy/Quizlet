import 'package:flutter/material.dart';
import '../../core/app_spacing.dart';
import 'profile_screen.dart';
import '../../models/game_settings.dart';
import '../../view_models/game_setup_view_model.dart';
import 'question_screen.dart';
import '../../repositories/trivia_repository.dart';
import '../widgets/voice_command_button.dart';

export '../../models/game_settings.dart';

class GameSetupScreen extends StatefulWidget {
  const GameSetupScreen({
    super.key,
    this.onStart,
    this.initialPassAndPlay = false,
    this.challengeSetup = false,
    this.trivia,
  });

  final ValueChanged<GameSettings>? onStart;

  /// Loads the categories. It can be replaced in tests.
  final TriviaRepository? trivia;
  final bool initialPassAndPlay;
  final bool challengeSetup;

  @override
  State<GameSetupScreen> createState() => _GameSetupScreenState();
}

class _GameSetupScreenState extends State<GameSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _model = GameSetupViewModel(
    trivia: widget.trivia,
    initialPassAndPlay: widget.initialPassAndPlay,
  );

  // The controllers stay here so switching layouts keeps the player names.
  final _names = List.generate(4, (_) => TextEditingController());

  @override
  void initState() {
    super.initState();
    _model.loadCategories();
  }

  @override
  void dispose() {
    for (final controller in _names) {
      controller.dispose();
    }
    _model.dispose();
    super.dispose();
  }

  String? _validateName(String? text) =>
      _model.validateName(text, [for (final name in _names) name.text]);

  void _startQuiz() {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    final settings = _model.buildSettings([
      for (final name in _names) name.text,
    ]);

    final onStart = widget.onStart;
    if (onStart != null) {
      onStart(settings);
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => QuestionScreen(settings: settings)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.challengeSetup ? 'Challenge setup' : 'Game Setup'),
        actions: [
          VoiceCommandButton(
            commands: {
              'start': [
                'start',
                'go',
                'play',
                widget.challengeSetup ? 'send' : 'start quiz',
              ],
              if (!widget.challengeSetup) ...{
                'passAndPlay': ['pass and play', 'pass-and-play'],
                'solo': ['solo', 'alone', 'single player'],
              },
            },
            onCommand: (action) {
              switch (action) {
                case 'start':
                  _startQuiz();
                case 'passAndPlay':
                  _model.selectPassAndPlay(true);
                case 'solo':
                  _model.selectPassAndPlay(false);
              }
            },
          ),
          IconButton(
            tooltip: 'Profile',
            icon: const Icon(Icons.account_circle),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _model,
          builder: (context, _) => LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 600;
            final quizOptions = _buildQuizOptions(theme);
            final playerOptions = _buildPlayerOptions(theme);

            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.all(context.space.lg),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 880),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Choose your round',
                          style: theme.textTheme.headlineSmall,
                        ),
                        SizedBox(height: context.space.sm),
                        Text(
                          widget.challengeSetup
                              ? 'Both players will get these questions.'
                              : 'Pick your questions and who’s playing.',
                        ),
                        SizedBox(height: context.space.lg),
                        if (widget.challengeSetup)
                          quizOptions
                        else if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: quizOptions),
                              SizedBox(width: context.space.lg),
                              Expanded(child: playerOptions),
                            ],
                          )
                        else ...[
                          quizOptions,
                          SizedBox(height: context.space.lg),
                          playerOptions,
                        ],
                        SizedBox(height: context.space.lg),
                        FilledButton.icon(
                          onPressed: _startQuiz,
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(
                            widget.challengeSetup
                                ? 'Send challenge'
                                : 'Start quiz',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
          ),
        ),
      ),
    );
  }

  Widget _buildQuizOptions(ThemeData theme) {
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: EdgeInsets.all(context.space.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: context.space.md,
          children: [
            Text(
              'Questions',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            _dropdown(
              'Category',
              _model.categoryId,
              _model.categoryChoices,
              _model.selectCategory,
              optionLabel: _model.categoryName,
            ),
            if (_model.loadingCategories)
              const Text('Loading categories…')
            else if (_model.categoryLoadFailed || _model.savedCategories)
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: context.space.sm,
                children: [
                  Text(
                    _model.savedCategories
                        ? 'Showing saved categories.'
                        : 'Showing basic categories.',
                  ),
                  TextButton(
                    onPressed: _model.loadCategories,
                    child: const Text('Retry categories'),
                  ),
                ],
              ),
            _dropdown(
              'Difficulty',
              _model.difficulty,
              GameSetupViewModel.difficulties,
              _model.selectDifficulty,
            ),
            _dropdown(
              'Question count',
              _model.questionCount,
              _model.questionChoices,
              _model.selectQuestionCount,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlayerOptions(ThemeData theme) {
    return Card(
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: EdgeInsets.all(context.space.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: context.space.md,
          children: [
            Text(
              'Players',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Solo')),
                ButtonSegment(value: true, label: Text('Pass-and-play')),
              ],
              selected: {_model.passAndPlay},
              onSelectionChanged: (value) =>
                  _model.selectPassAndPlay(value.first),
            ),
            if (_model.passAndPlay) ...[
              _dropdown(
                'Number of players',
                _model.playerCount,
                GameSetupViewModel.playerCounts,
                _model.selectPlayerCount,
              ),
              for (var index = 0; index < _model.playerCount; index++)
                TextFormField(
                  controller: _names[index],
                  decoration: InputDecoration(labelText: 'Player ${index + 1}'),
                  textCapitalization: TextCapitalization.words,
                  validator: _validateName,
                ),
            ] else
              Text(
                'Play on your own.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _dropdown<T>(
    String label,
    T selected,
    List<T> choices,
    ValueChanged<T> onChanged, {
    String Function(T)? optionLabel,
  }) {
    return DropdownButtonFormField<T>(
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final choice in choices)
          DropdownMenuItem<T>(
            value: choice,
            child: Text(optionLabel?.call(choice) ?? '$choice'),
          ),
      ],
      onChanged: (value) {
        if (value != null) onChanged(value);
      },
    );
  }
}
