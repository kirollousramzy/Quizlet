import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/app_spacing.dart';
import '../../models/accuracy_stats.dart';

/// Profile card with accuracy charts: correct answers per category and the
/// accuracy of the latest solo matches. Colours come from the theme.
class AccuracyCard extends StatefulWidget {
  const AccuracyCard({super.key, required this.ownerUid, required this.load});

  final String ownerUid;

  /// Loads the statistics from the view-model.
  final Future<AccuracyStats> Function(String ownerUid) load;

  @override
  State<AccuracyCard> createState() => _AccuracyCardState();
}

class _AccuracyCardState extends State<AccuracyCard> {
  late Future<AccuracyStats> _stats = _load();

  Future<AccuracyStats> _load() => widget.load(widget.ownerUid);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.surfaceContainerLow,
      child: Padding(
        padding: EdgeInsets.all(context.space.lg),
        child: FutureBuilder<AccuracyStats>(
          future: _stats,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Row(
                children: [
                  const Expanded(child: Text('Could not load your accuracy.')),
                  TextButton(
                    onPressed: () => setState(() { _stats = _load(); }),
                    child: const Text('Retry'),
                  ),
                ],
              );
            }
            final stats = snapshot.data;
            if (stats == null) {
              return const LinearProgressIndicator();
            }
            return _AccuracyContent(stats: stats);
          },
        ),
      ),
    );
  }
}

class _AccuracyContent extends StatelessWidget {
  const _AccuracyContent({required this.stats});

  final AccuracyStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final header = Row(
      children: [
        Expanded(child: Text('Accuracy', style: text.titleMedium)),
        if (!stats.isEmpty)
          Text(
            '${stats.overallPercent}%',
            style: text.headlineSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
      ],
    );
    if (stats.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: context.space.sm,
        children: [
          header,
          const Text('Play a solo round to see your accuracy charts.'),
        ],
      );
    }

    final byCategory = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.space.sm,
      children: [
        Text('By category', style: text.labelLarge),
        for (final point in stats.byCategory) _CategoryBar(point: point),
      ],
    );
    final trend = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.space.sm,
      children: [
        Text('Latest solo matches', style: text.labelLarge),
        SizedBox(
          height: 140,
          child: _TrendChart(points: stats.recentMatches),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 600;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: context.space.lg,
          children: [
            header,
            Text(
              '${stats.correctAnswers} of ${stats.totalAnswers} answers '
              'correct in solo rounds',
              style: text.bodyMedium,
            ),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: context.space.xl,
                children: [
                  Expanded(child: byCategory),
                  Expanded(child: trend),
                ],
              )
            else ...[
              byCategory,
              trend,
            ],
          ],
        );
      },
    );
  }
}

/// One horizontal bar: the share of correct answers in a category.
class _CategoryBar extends StatelessWidget {
  const _CategoryBar({required this.point});

  final AccuracyPoint point;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label:
          '${point.label}: ${point.percent} percent, '
          '${point.correct} of ${point.total} correct',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.space.xs,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  point.label,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ),
              Text('${point.percent}%', style: theme.textTheme.bodySmall),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(context.space.radius),
            child: LinearProgressIndicator(
              value: point.ratio,
              minHeight: 10,
              color: theme.colorScheme.primary,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
  }
}

/// A line chart of accuracy per match, from 0% to 100%.
class _TrendChart extends StatelessWidget {
  const _TrendChart({required this.points});

  final List<AccuracyPoint> points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final description = points
        .map((p) => '${p.label}: ${p.percent} percent')
        .join(', ');
    return Semantics(
      label: 'Accuracy of the latest solo matches. $description',
      child: CustomPaint(
        painter: _TrendPainter(
          values: [for (final p in points) p.ratio],
          line: theme.colorScheme.primary,
          grid: theme.colorScheme.outlineVariant,
          labelStyle: theme.textTheme.labelSmall,
          labels: [for (final p in points) p.label],
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.values,
    required this.line,
    required this.grid,
    required this.labels,
    this.labelStyle,
  });

  final List<double> values;
  final List<String> labels;
  final Color line;
  final Color grid;
  final TextStyle? labelStyle;

  static const _axisWidth = 36.0;
  static const _labelHeight = 18.0;

  void _text(Canvas canvas, String text, Offset at, {bool right = false}) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = right ? at.dx - painter.width : at.dx - painter.width / 2;
    painter
      ..paint(canvas, Offset(dx, at.dy - painter.height / 2))
      ..dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final chart = Rect.fromLTRB(
      _axisWidth,
      6,
      size.width - 8,
      size.height - _labelHeight,
    );
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final level in [0.0, 0.5, 1.0]) {
      final y = chart.bottom - level * chart.height;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
      _text(
        canvas,
        '${(level * 100).round()}%',
        Offset(chart.left - 6, y),
        right: true,
      );
    }
    if (values.isEmpty) return;

    Offset at(int i) {
      final x = values.length == 1
          ? chart.center.dx
          : chart.left + chart.width * i / (values.length - 1);
      return Offset(x, chart.bottom - values[i].clamp(0, 1) * chart.height);
    }

    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
    final dot = Paint()..color = line;
    // Label every match when there is room, otherwise only some of them.
    final step = max(1, (values.length / 5).ceil());
    for (var i = 0; i < values.length; i++) {
      canvas.drawCircle(at(i), 4, dot);
      if (i % step == 0 || i == values.length - 1) {
        _text(canvas, labels[i], Offset(at(i).dx, size.height - 8));
      }
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.values != values ||
      old.line != line ||
      old.grid != grid ||
      old.labelStyle != labelStyle;
}
