import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'kit.dart';

/// The Material theme only covers what Flutter draws for us (text selection,
/// scaffold, dialogs); every screen draws itself from the kit.
ThemeData appTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: kSapphire,
    onPrimary: Colors.white,
    secondary: kCareTeal,
    onSecondary: Colors.white,
    error: kRed,
    onError: Colors.white,
    surface: Colors.white,
    onSurface: kInk,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: kBg,
    fontFamily: kFont,
    fontFamilyFallback: const ['NotoSansDevanagari'],
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    dividerColor: kLine,
    cupertinoOverrideTheme: const CupertinoThemeData(primaryColor: kSapphire),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: kSapphire,
      selectionColor: kSapphire.withAlpha(51),
      selectionHandleColor: kSapphire,
    ),
  );
}
