import 'package:flutter/material.dart';

/// Design tokens from the SarvaMed design system 2.0 ("Sovereign Sapphire").
/// Every colour, size and timing in the app comes from here; screens never
/// hard-code a value.
abstract final class SmColors {
  // Brand
  static const sapphire = Color(0xFF193A65); // Royal Sapphire: primary actions
  static const midnight = Color(0xFF10243E); // Midnight Navy: headings, dark surfaces
  static const platinum = Color(0xFFB4CCCB); // Platinum: accents on dark
  static const pearl = Color(0xFFF6F7F8); // Arctic Pearl: light surfaces
  static const mist = Color(0xFFE7EBF2); // Mist Blue: tints, info panels
  static const careTeal = Color(0xFF3E8E8A); // Care Teal: logo pill, shapes only
  static const careTealText = Color(0xFF2B7772); // Care Teal for small text (4.5:1)
  static const careTealTint = Color(0xFFE5F1F0);

  // Semantic: text and icons, then the tint behind them
  static const successText = Color(0xFF1E6B45);
  static const successTint = Color(0xFFE3F1EA);
  static const warningText = Color(0xFF995800);
  static const warningTint = Color(0xFFFDF1E4);
  static const dangerText = Color(0xFFA23B3B);
  static const dangerTint = Color(0xFFFBE7E7);
  static const dangerBorder = Color(0xFFEBC9C9);
  static const info = Color(0xFF2C5A97);
  static const infoTint = Color(0xFFEEF3FA);

  // Text
  static const textPrimary = Color(0xFF10243E); // 15.6:1
  static const textStrong = Color(0xFF33445C); // 9.9:1
  static const textBody = Color(0xFF4A5B73); // 6.9:1
  static const textSecondary = Color(0xFF5B6B82); // 5.4:1
  static const textMuted = Color(0xFF7A8BA3); // 3.5:1, large text only
  static const textOnDark = Color(0xFFC9D6EA);

  // Surfaces and lines
  static const background = Color(0xFFF3F6FA);
  static const surface = Color(0xFFFFFFFF);
  static const divider = Color(0xFFEEF2F7);
  static const chipBorder = Color(0xFFDCE3EE);
  static const inputBorder = Color(0xFFCCD6E4);
  static const controlOff = Color(0xFFC3CEDD);
  static const skeletonBase = Color(0xFFE4EAF2);

  // Gradients
  static const heroBand = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF0C1D33), Color(0xFF10243E), Color(0xFF142E52)],
  );
  static const primaryButton = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF24508C), Color(0xFF193A65)],
  );
  static const featureCard = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2C5A97), Color(0xFF193A65), Color(0xFF10243E)],
  );
}

/// 4px base spacing scale.
abstract final class SmSpace {
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;

  static const double screenMargin = 20;
  static const double cardPadding = 16;
  static const double sectionGap = 20;
}

abstract final class SmRadius {
  static const double iconTile = 12;
  static const double input = 14;
  static const double button = 16;
  static const double card = 20;
  static const double navBar = 24;
  static const double sheet = 32;
  static const double pill = 999;
}

abstract final class SmShadows {
  static const card = [
    BoxShadow(
      color: Color(0x0F10243E), // 6%
      offset: Offset(0, 6),
      blurRadius: 18,
    ),
  ];
  static const raised = [
    BoxShadow(
      color: Color(0x1F10243E), // 12%
      offset: Offset(0, 14),
      blurRadius: 30,
    ),
  ];
  static const primaryButton = [
    BoxShadow(
      color: Color(0x47193A65), // 28%
      offset: Offset(0, 14),
      blurRadius: 28,
    ),
  ];
  static const sheet = [
    BoxShadow(
      color: Color(0x400A1628), // 25%
      offset: Offset(0, -20),
      blurRadius: 50,
    ),
  ];
}

/// Component sizes.
abstract final class SmSize {
  static const double buttonPrimary = 56;
  static const double buttonSecondary = 52;
  static const double buttonGhost = 48;
  static const double minTouch = 44;
  static const double navBarHeight = 70;
  static const double iconTile = 44;
}

/// Motion: quick to start, gentle to settle. Skipped when the phone asks
/// for reduced motion (check [SmMotion.reduced] before animating).
abstract final class SmMotion {
  static const sheetOpen = Duration(milliseconds: 500);
  static const sheetClose = Duration(milliseconds: 280);
  static const stagger = Duration(milliseconds: 50);
  static const press = Duration(milliseconds: 150);
  static const toggle = Duration(milliseconds: 200);
  static const skeletonFade = Duration(milliseconds: 400);
  static const skeletonCycle = Duration(milliseconds: 1200);
  static const swaraBob = Duration(milliseconds: 3400);
  static const screenHandoff = Duration(milliseconds: 2400);

  static const sheetOpenCurve = Cubic(0.2, 0.85, 0.25, 1);
  static const sheetCloseCurve = Cubic(0.4, 0, 0.9, 0.6);
  static const staggerCurve = Cubic(0.2, 0.8, 0.2, 1);

  static const double pressScale = 0.97;

  /// True when the phone asks for reduced motion.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;
}
