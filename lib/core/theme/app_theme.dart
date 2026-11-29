import 'package:flutter/material.dart';

import 'tokens.dart';
import 'typography.dart';

/// Builds the Material theme from the design tokens. Components in
/// `core/widgets` are drawn by us; this theme only keeps the parts Flutter
/// draws for us (text selection, scaffold, dialogs) consistent.
abstract final class SmTheme {
  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: SmColors.sapphire,
      onPrimary: Colors.white,
      secondary: SmColors.careTeal,
      onSecondary: Colors.white,
      error: SmColors.dangerText,
      onError: Colors.white,
      surface: SmColors.surface,
      onSurface: SmColors.textPrimary,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: SmColors.background,
      fontFamily: SmText.family,
      fontFamilyFallback: SmText.fallback,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      visualDensity: VisualDensity.standard,
      dividerColor: SmColors.divider,
    );

    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        displayLarge: SmText.display,
        headlineLarge: SmText.h1,
        headlineMedium: SmText.h2,
        titleLarge: SmText.title,
        titleMedium: SmText.section,
        bodyLarge: SmText.bodyStrong,
        bodyMedium: SmText.body,
        bodySmall: SmText.small,
        labelSmall: SmText.overline,
        labelLarge: SmText.button,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: SmColors.sapphire,
        selectionColor: SmColors.sapphire.withAlpha(51),
        selectionHandleColor: SmColors.sapphire,
      ),
    );
  }
}
