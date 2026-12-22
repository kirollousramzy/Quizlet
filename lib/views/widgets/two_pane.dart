import 'package:flutter/material.dart';

import '../../core/app_spacing.dart';

/// Shows [first] above [second] on a phone, and side by side on a tablet or
/// in landscape. Rotating keeps the state of both parts.
class TwoPane extends StatelessWidget {
  const TwoPane({super.key, required this.first, required this.second});

  final List<Widget> first;
  final List<Widget> second;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 680;
        return Flex(
          direction: wide ? Axis.horizontal : Axis.vertical,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: wide
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.stretch,
          spacing: context.space.lg,
          children: [
            for (final pane in [first, second])
              Expanded(
                flex: wide ? 1 : 0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: pane,
                ),
              ),
          ],
        );
      },
    );
  }
}
