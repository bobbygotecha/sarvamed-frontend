import 'package:flutter/painting.dart';

/// Design tokens: every colour, shadow, radius and gap the screens use.
/// Screens never write a raw colour; they pick one of these.

const kFont = 'PlusJakartaSans';

/// Scripts the brand font lacks: Hindi/Marathi, then the South and East
/// Indian scripts the language picker offers.
const kFontFallback = ['NotoSansDevanagari', 'NotoSansKannada', 'NotoSansTamil', 'NotoSansTelugu', 'NotoSansBengali'];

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

// ── Accents and on-dark text ────────────────────────────────────────────────
const kOrange = Color(0xFFE58F45); // "needs attention" dots
const kCobalt = Color(0xFF24508C); // top of vertical sapphire gradients
const kSky = Color(0xFFDCE6F5); // pale blue avatar and chip fills
const kHint = Color(0xFFA9B7CB); // input placeholders
const kOnDarkDim = Color(0xFFB9C7DA); // tertiary text on navy
const kOnDarkHi = Color(0xFFD6E0EE); // body text on navy
const kTealHi = Color(0xFFD2E3E2); // teal labels on navy
const kTealText = Color(0xFF2B7772); // teal text on white (AA)
const kTealDeep = Color(0xFF8FB1AF); // end of teal gradients
const kMintText = Color(0xFF9BE3BE); // green text on navy
const kCamera = Color(0xFF0E0E10); // camera and viewer black

// ── Translucent overlays (alpha in %) ───────────────────────────────────────
const kInk00 = Color(0x0010243E);
const kInk05 = Color(0x0D10243E);
const kInk06 = Color(0x0F10243E);
const kInk07 = Color(0x1210243E);
const kInk08 = Color(0x1410243E);
const kInk09 = Color(0x1710243E);
const kInk10 = Color(0x1A10243E);
const kInk12 = Color(0x1F10243E);
const kInk14 = Color(0x2410243E);
const kInk18 = Color(0x2E10243E);
const kInk20 = Color(0x3310243E);
const kInk22 = Color(0x3810243E);
const kInk25 = Color(0x4010243E);
const kInk32 = Color(0x5210243E);
const kInk35 = Color(0x5910243E);
const kInk82 = Color(0xD110243E);
const kWhite00 = Color(0x00FFFFFF);
const kWhite04 = Color(0x0AFFFFFF);
const kWhite05 = Color(0x0DFFFFFF);
const kWhite06 = Color(0x0FFFFFFF);
const kWhite07 = Color(0x12FFFFFF);
const kWhite08 = Color(0x14FFFFFF);
const kWhite10 = Color(0x1AFFFFFF);
const kWhite12 = Color(0x1FFFFFFF);
const kWhite14 = Color(0x24FFFFFF);
const kWhite15 = Color(0x26FFFFFF);
const kWhite16 = Color(0x29FFFFFF);
const kWhite18 = Color(0x2EFFFFFF);
const kWhite20 = Color(0x33FFFFFF);
const kWhite22 = Color(0x38FFFFFF);
const kWhite24 = Color(0x3DFFFFFF);
const kWhite25 = Color(0x40FFFFFF);
const kWhite28 = Color(0x47FFFFFF);
const kWhite30 = Color(0x4DFFFFFF);
const kWhite35 = Color(0x59FFFFFF);
const kWhite40 = Color(0x66FFFFFF);
const kWhite45 = Color(0x73FFFFFF);
const kWhite50 = Color(0x80FFFFFF);
const kWhite60 = Color(0x99FFFFFF);
const kWhite70 = Color(0xB3FFFFFF);
const kWhite72 = Color(0xB8FFFFFF);
const kWhite78 = Color(0xC7FFFFFF);
const kWhite80 = Color(0xCCFFFFFF);
const kWhite82 = Color(0xD1FFFFFF);
const kWhite85 = Color(0xD9FFFFFF);
const kWhite90 = Color(0xE6FFFFFF);
const kWhite92 = Color(0xEBFFFFFF);
const kWhite94 = Color(0xF0FFFFFF);
const kWhite95 = Color(0xF2FFFFFF);
const kWhite97 = Color(0xF7FFFFFF);

// ── More named colours and overlays ─────────────────────────────────────────
const kIce = Color(0xFFDCE8F8);
const kOnline = Color(0xFF3FBF7F);
const kCloud = Color(0xFFF1F4F9);
const kFog = Color(0xFFE4EAF2);
const kTealPale = Color(0xFFE3ECEB);
const kPayBlue = Color(0xFF1A56C4);
const kPaperWarm = Color(0xFFFFFEFB);
const kBgSoft = Color(0xFFF8FAFC);
const kGreenWash = Color(0xFFF1F8F4);
const kIceSoft = Color(0xFFEDF2F9);
const kBlueWash = Color(0xFFEAF1FB);
const kFieldLine = Color(0xFFE9EEF6);
const kGold = Color(0xFFE9C08F);
const kPayBlueTint = Color(0xFFE8F0FE);
const kGreenLine = Color(0xFFD5E9DD);
const kSlate = Color(0xFF9FB3CF);
const kPhonePe = Color(0xFF5F259F);
const kNavyInk = Color(0xFF0A1628);
const kHaloSoft = Color(0xFFC4D4EC);
const kAzureBright = Color(0xFF4678C8);
const kHalo = Color(0xFF96B9F0);
const kShade = Color(0xFF040C18);
const kBlack = Color(0xFF000000);
const kAzure00 = Color(0x002C5A97);
const kAzure10 = Color(0x1A2C5A97);
const kAzure12 = Color(0x1F2C5A97);
const kAzure15 = Color(0x262C5A97);
const kAzure35 = Color(0x592C5A97);
const kAzure45 = Color(0x732C5A97);
const kAzure60 = Color(0x992C5A97);
const kAzureBright55 = Color(0x8C4678C8);
const kBlack00 = Color(0x00000000);
const kBlack35 = Color(0x59000000);
const kBlack50 = Color(0x80000000);
const kBlack55 = Color(0x8C000000);
const kBlack75 = Color(0xBF000000);
const kCobalt00 = Color(0x0024508A);
const kCobalt33 = Color(0x5524508A);
const kGlow00 = Color(0x002A5590);
const kGlow60 = Color(0x992A5590);
const kHalo00 = Color(0x0096B9F0);
const kHalo25 = Color(0x4096B9F0);
const kHalo32 = Color(0x5296B9F0);
const kHalo45 = Color(0x7396B9F0);
const kHaloSoft70 = Color(0xB3C4D4EC);
const kMint14 = Color(0x247FD3A8);
const kMint16 = Color(0x297FD3A8);
const kMint18 = Color(0x2E7FD3A8);
const kMint20 = Color(0x337FD3A8);
const kMint30 = Color(0x4D7FD3A8);
const kMint35 = Color(0x597FD3A8);
const kSapphire00 = Color(0x00193A65);
const kSapphire08 = Color(0x14193A65);
const kSapphire10 = Color(0x1A193A65);
const kSapphire12 = Color(0x1F193A65);
const kSapphire14 = Color(0x24193A65);
const kSapphire18 = Color(0x2E193A65);
const kSapphire25 = Color(0x40193A65);
const kSapphire28 = Color(0x47193A65);
const kSapphire30 = Color(0x4D193A65);
const kSapphire35 = Color(0x59193A65);
const kSapphire40 = Color(0x66193A65);
const kSapphire45 = Color(0x73193A65);
const kShade25 = Color(0x40040C18);
const kShade30 = Color(0x4D040C18);
const kShade35 = Color(0x59040C18);
const kShade40 = Color(0x66040C18);
const kTeal14 = Color(0x24B4CCCB);
const kTeal20 = Color(0x33B4CCCB);
const kTeal22 = Color(0x38B4CCCB);
const kTeal25 = Color(0x40B4CCCB);
const kTeal35 = Color(0x59B4CCCB);
const kTeal40 = Color(0x66B4CCCB);
const kTeal45 = Color(0x73B4CCCB);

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
