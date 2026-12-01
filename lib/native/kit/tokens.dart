import 'package:flutter/painting.dart';

/// Design tokens: every colour, shadow, radius and gap the screens use.
/// Screens never write a raw colour; they pick one of these.

const kFont = 'PlusJakartaSans';

// ── Ink (text) ──────────────────────────────────────────────────────────────
const kInk = Color(0xFF10243E); // headings, primary text
const kInk2 = Color(0xFF33445C); // strong secondary text
const kBody = Color(0xFF4A5B73); // paragraphs
const kSub = Color(0xFF5B6B82); // captions
const kMuted = Color(0xFF7A8BA3); // hints, timestamps
const kFaint = Color(0xFF93A3B8); // disabled, placeholders

// ── Brand ───────────────────────────────────────────────────────────────────
const kSapphire = Color(0xFF193A65); // primary
const kAzure = Color(0xFF2C5A97); // primary, lighter
const kNavy = Color(0xFF10243E); // darkest surfaces
const kNavyDeep = Color(0xFF0C1D33);
const kNavyMid = Color(0xFF142E52);
const kGlow = Color(0xFF2A5590); // radial highlight on navy
const kTeal = Color(0xFFB4CCCB); // accent on navy
const kOnDark = Color(0xFFC9D6EA); // secondary text on navy

// ── Surfaces & lines ────────────────────────────────────────────────────────
const kBg = Color(0xFFF3F6FA);
const kPaper = Color(0xFFF6F7F8);
const kMist = Color(0xFFE7EBF2);
const kField = Color(0xFFF4F6FA);
const kLine = Color(0xFFEEF2F7);
const kChipLine = Color(0xFFDCE3EE);
const kBorder = Color(0xFFE1E7F0);
const kBorderSoft = Color(0xFFE8EDF4);
const kBorderStrong = Color(0xFFCCD6E4);
const kDash = Color(0xFFC3CEDD);

// ── Tints (icon tiles, pills, banners) ──────────────────────────────────────
const kBlueTint = Color(0xFFEEF3FA);
const kGreen = Color(0xFF1E6B45);
const kGreenTint = Color(0xFFE3F1EA);
const kLive = Color(0xFF2F9E6E);
const kMint = Color(0xFF7FD3A8);
const kAmber = Color(0xFF995800);
const kAmberTint = Color(0xFFFDF1E4);
const kAmberSoft = Color(0xFFFDF6EE);
const kAmberLine = Color(0xFFF3DFC6);
const kRed = Color(0xFFBA3D37);
const kRedTint = Color(0xFFFBEAE9);
const kCareTeal = Color(0xFF3E8E8A); // logo pill, shapes only
const kTealTint = Color(0xFFE8F1F0);
const kTealLine = Color(0xFFD5E3E2);
const kStar = Color(0xFFE0A43A);

/// Colour pairs for tinted pills, tiles and banners.
enum Tone {
  blue(kBlueTint, kSapphire),
  green(kGreenTint, kGreen),
  amber(kAmberTint, kAmber),
  red(kRedTint, kRed),
  teal(kTealTint, kSapphire),
  neutral(kBg, kBody),
  white(Color(0xFFFFFFFF), kSapphire);

  const Tone(this.bg, this.fg);
  final Color bg;
  final Color fg;
}

// ── Gradients ───────────────────────────────────────────────────────────────
const kPrimaryGradient = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF24508C), kSapphire]);
const kActiveGradient = LinearGradient(begin: Alignment(-0.5, -1), end: Alignment(0.5, 1), colors: [kAzure, kSapphire]);
const kNavyGradient = LinearGradient(begin: Alignment(-0.4, -1), end: Alignment(0.4, 1), colors: [kNavyMid, kNavy]);
const kNavyGlow = RadialGradient(center: Alignment(0.8, -1), radius: 1.1, colors: [kGlow, Color(0x002A5590)], stops: [0, 0.7]);
const kTealWash = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kTealTint, kPaper]);
const kAmberWash = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kAmberSoft, kPaper]);

// ── Shadows ─────────────────────────────────────────────────────────────────
/// A CSS box-shadow: x, y, blur, colour (and spread).
BoxShadow sh(double x, double y, double blur, Color color, {double spread = 0}) => BoxShadow(
      offset: Offset(x, y),
      // CSS blur is twice the Gaussian sigma; Flutter's blurRadius maps to
      // sigma = r * 0.57735 + 0.5
      blurRadius: blur <= 0 ? 0 : ((blur / 2 - 0.5) / 0.57735).clamp(0.0, 400.0),
      spreadRadius: spread,
      color: color,
    );

const cardShadow = [BoxShadow(offset: Offset(0, 6), blurRadius: 14.7, color: Color(0x0F10243E))];
const softShadow = [BoxShadow(offset: Offset(0, 4), blurRadius: 9.5, color: Color(0x0F10243E))];
const floatShadow = [BoxShadow(offset: Offset(0, 6), blurRadius: 12.99, color: Color(0x1F10243E))];
const buttonShadow = [BoxShadow(offset: Offset(0, 14), blurRadius: 23.38, color: Color(0x47193A65))];
const selectedShadow = [BoxShadow(offset: Offset(0, 8), blurRadius: 16.45, color: Color(0x1F193A65))];
const activeShadow = [BoxShadow(offset: Offset(0, 10), blurRadius: 16.45, color: Color(0x4D193A65))];

// ── Spacing (8-point grid) & radii ──────────────────────────────────────────
const kPad = 20.0; // screen side padding
const kGap = 16.0; // between cards
const kSection = 24.0; // between sections
const kRadiusCard = 20.0;
const kRadiusTile = 12.0;
const kRadiusButton = 16.0;
