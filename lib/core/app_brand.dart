import 'package:flutter/material.dart';

import 'app_spacing.dart';

class AppBrand extends StatelessWidget {
  const AppBrand({super.key, required this.size, this.foregroundColor});

  final double size;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: context.space.md,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.22),
          child: Image.asset(
            'assets/images/quizlet_logo.png',
            width: size,
            height: size,
            excludeFromSemantics: true,
          ),
        ),
        Text(
          'Quiz Arena',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            color: foregroundColor ?? theme.colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
