import 'package:flutter/material.dart';

import '../../core/app_spacing.dart';
import '../../view_models/match_history_view_model.dart';
import '../../models/match_result.dart';
import 'results_screen.dart';

class MatchHistoryScreen extends StatefulWidget {
  const MatchHistoryScreen({
    super.key,
    required this.ownerUid,
    this.viewModel,
  });

  final String ownerUid;

  /// Replaces the view-model in tests.
  final MatchHistoryViewModel? viewModel;

  @override
  State<MatchHistoryScreen> createState() => _MatchHistoryScreenState();
}

class _MatchHistoryScreenState extends State<MatchHistoryScreen> {
  late final _model =
      widget.viewModel ?? MatchHistoryViewModel(ownerUid: widget.ownerUid);

  @override
  void dispose() {
    // A view-model passed in by a test is disposed by the test.
    if (widget.viewModel == null) _model.dispose();
    super.dispose();
  }

  Future<void> _openMatch(MatchSummary summary) async {
    try {
      final result = await _model.open(summary);
      if (result == null || !mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => ResultsScreen(result: result)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this match.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final format = MaterialLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Match history')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _model,
          builder: (context, _) => FutureBuilder<List<MatchSummary>>(
          future: _model.matches,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Could not load match history.'),
                    TextButton(
                      onPressed: _model.refresh,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              );
            }
            final matches = snapshot.requireData;
            if (matches.isEmpty) {
              return const Center(child: Text('No saved matches yet.'));
            }

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 880),
                child: GridView.builder(
                  padding: EdgeInsets.all(context.space.lg),
                  itemCount: matches.length,
                  // One column on a phone, two on a tablet or in landscape.
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 480,
                    mainAxisExtent: MediaQuery.textScalerOf(context).scale(80),
                    crossAxisSpacing: context.space.sm,
                    mainAxisSpacing: context.space.sm,
                  ),
                  itemBuilder: (context, index) {
                    final match = matches[index];
                    final date = format.formatShortDate(match.playedAt);
                    final time = format.formatTimeOfDay(
                      TimeOfDay.fromDateTime(match.playedAt),
                    );
                    final players = MatchHistoryViewModel.playersOf(match);
                    return Card(
                      margin: EdgeInsets.zero,
                      color: colors.surfaceContainerLow,
                      child: ListTile(
                        leading: const Icon(Icons.history),
                        title: Text(
                          MatchHistoryViewModel.titleOf(match),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text('$date · $time · $players'),
                        trailing: _model.openingId == match.id
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text('${match.score} pts'),
                        onTap: _model.openingId == null
                            ? () => _openMatch(match)
                            : null,
                      ),
                    );
                  },
                ),
              ),
            );
          },
          ),
        ),
      ),
    );
  }
}
