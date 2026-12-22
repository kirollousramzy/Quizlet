import 'package:flutter/material.dart';

/// The spacing scale of the app. It is part of both themes, so widgets read
/// it with `context.space` instead of using their own numbers.
class AppSpacing extends ThemeExtension<AppSpacing> {
  const AppSpacing();

  double get xs => 4;
  double get sm => 8;
  double get md => 12;
  double get lg => 16;
  double get xl => 24;
  double get xxl => 64;

  /// The corner radius of cards, fields and bars.
  double get radius => 12;

  @override
  AppSpacing copyWith() => this;

  @override
  AppSpacing lerp(AppSpacing? other, double t) => this;
}

extension AppSpacingContext on BuildContext {
  AppSpacing get space =>
      Theme.of(this).extension<AppSpacing>() ?? const AppSpacing();
}
