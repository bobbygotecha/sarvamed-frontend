import 'dart:io' as io;
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/i18n.dart';
import 'glass.dart';
import 'glass_header.dart';
import 'native_dialogs.dart';
import 'native_segmented.dart';
import 'svg_text.dart';
import 'svgs_data.dart';
import 'sheet.dart';
import 'tokens.dart';

export '../../core/i18n.dart' show appLang, tr, trn;
export 'async.dart';
export 'decor.dart';
export 'gestures.dart';
export 'glass.dart';
export 'pickers.dart';
export 'sheet.dart';
export 'sticky.dart';
export 'tokens.dart';

/// Building blocks for the hand-built native screens. Values follow the
/// canvas (CSS px); helpers convert CSS ideas (em letter-spacing, CSS shadow
/// blur) into their Flutter equivalents so screens read like the design.

/// A design colour written as in CSS: 0xRRGGBB plus an opacity.
Color rgba(int r, int g, int b, double a) => Color.fromRGBO(r, g, b, a);

/// Text with the design's type: [size] px, [w] weight (400–800), [ls] in em.
class T extends StatelessWidget {
  const T(
    this.text, {
    super.key,
    this.size = 15,
    this.w = 400,
    this.color = kInk,
    this.ls = 0,
    this.lh,
    this.align,
    this.maxLines,
    this.ellipsis = false,
    this.deva = false,
    this.decoration,
  });

  final String text;
  final double size;
  final int w;
  final Color color;
  final double ls;
  final double? lh;
  final TextAlign? align;
  final int? maxLines;
  final bool ellipsis;
  final bool deva;
  final TextDecoration? decoration;

  @override
  Widget build(BuildContext context) => Text(
        tr(text),
        textAlign: align,
        maxLines: maxLines ?? (ellipsis ? 1 : null),
        overflow: ellipsis ? TextOverflow.ellipsis : null,
        softWrap: maxLines != 1 && !ellipsis,
        style: ts(size: size, w: w, color: color, ls: ls, lh: lh, deva: deva, decoration: decoration),
      );
}

TextStyle ts(
        {double size = 15, int w = 400, Color color = kInk, double ls = 0, double? lh, bool deva = false, TextDecoration? decoration}) =>
    TextStyle(
      fontFamily: deva ? 'NotoSansDevanagari' : kFont,
      fontFamilyFallback: kFontFallback,
      fontSize: size,
      fontWeight: FontWeight.values[((w ~/ 100) - 1).clamp(0, 8)],
      color: color,
      letterSpacing: ls * size,
      height: lh,
      leadingDistribution: TextLeadingDistribution.even,
      decoration: decoration ?? TextDecoration.none,
      decorationColor: color,
    );

/// Rich text runs: `R('Papa has ', w: 500)`, joined with [Rt].
class R {
  const R(this.text, {this.w, this.color, this.size});
  final String text;
  final int? w;
  final Color? color;
  final double? size;
}

class Rt extends StatelessWidget {
  const Rt(this.runs, {super.key, this.size = 15, this.w = 400, this.color = kInk, this.lh, this.align, this.ls = 0});
  final List<R> runs;
  final double size;
  final int w;
  final Color color;
  final double? lh;
  final double ls;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(
          style: ts(size: size, w: w, color: color, lh: lh, ls: ls),
          children: [
            for (final r in runs)
              TextSpan(
                text: tr(r.text),
                style: (r.w == null && r.color == null && r.size == null)
                    ? null
                    : ts(size: r.size ?? size, w: r.w ?? w, color: r.color ?? color, lh: lh, ls: ls),
              ),
          ],
        ),
        textAlign: align,
      );
}

/// One of the design's vector drawings (`svg#id` in the specs). Icons drawn
/// with `currentColor` take [color].
class Sv extends StatelessWidget {
  const Sv(this.id, {super.key, this.size = 24, this.w, this.h, this.color});
  final String id;
  final double size;
  final double? w;
  final double? h;
  final Color? color;

  static String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  @override
  Widget build(BuildContext context) {
    var s = kSvgs[id] ?? '<svg viewBox="0 0 24 24"></svg>';
    final c = color ?? DefaultTextStyle.of(context).style.color ?? kInk;
    s = s.replaceAll('currentColor', _hex(c));
    final pic = s.contains('<text')
        ? svgWithText(s, width: w ?? size, height: h ?? size)
        : SvgPicture.string(s, width: w ?? size, height: h ?? size);
    if (c.a < 1) {
      // svg colours cannot carry alpha in hex here; fade the whole drawing
      return Opacity(opacity: c.a, child: pic);
    }
    return pic;
  }
}

/// A picture from the design (`blob:` in the specs).
Widget img(String blob, {double? w, double? h, BoxFit fit = BoxFit.contain}) =>
    Image.asset('assets/images/blobs/$blob', width: w, height: h, fit: fit);

/// The press of a native control: a quick spring down and back, a light
/// haptic, then [onTap].
class Tap extends StatefulWidget {
  const Tap({super.key, required this.child, this.onTap, this.scale = 0.97, this.haptic = true, this.label});
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final bool haptic;

  /// What VoiceOver reads for a control with no text of its own (an icon).
  final String? label;

  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final tap = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.lightImpact();
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: Duration(milliseconds: _down ? 90 : 220),
        curve: _down ? Curves.easeOut : Curves.easeOutBack,
        child: AnimatedOpacity(
          opacity: _down ? 0.86 : 1,
          duration: Duration(milliseconds: _down ? 90 : 200),
          child: widget.child,
        ),
      ),
    );
    if (widget.onTap == null && widget.label == null) return tap;
    return Semantics(
      button: widget.onTap != null,
      label: trn(widget.label),
      excludeSemantics: widget.label != null,
      child: tap,
    );
  }
}

/// Gives a small control a tap area of at least [size] × [size] (44 pt,
/// Apple's minimum) around it, without changing how it looks.
class MinTap extends StatelessWidget {
  const MinTap({super.key, this.size = 44, required this.child});
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: BoxConstraints(minWidth: size, minHeight: size),
        child: Center(widthFactor: 1, heightFactor: 1, child: child),
      );
}

/// Limits how far the phone's text size can grow inside a compact visual
/// (an illustration, a card face, a step tracker) that has a fixed shape.
/// Body text elsewhere still follows the phone's setting.
class TextCap extends StatelessWidget {
  const TextCap({super.key, this.max = 1.0, required this.child});
  final double max;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return MediaQuery(data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: max)), child: child);
  }
}

/// A white rounded card, as most of the design's panels are.
class Card2 extends StatelessWidget {
  const Card2(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(16),
      this.radius = 20,
      this.color = Colors.white,
      this.shadow = cardShadow,
      this.border});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color color;
  final List<BoxShadow>? shadow;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius), boxShadow: shadow, border: border),
        child: child,
      );
}

/// Uppercase section label (letter-spaced, 12px, 800), with an optional
/// trailing widget (a count or a link) pushed to the right.
class Label extends StatelessWidget {
  const Label(this.text, {super.key, this.color = kSub, this.trailing, this.padding = EdgeInsets.zero, this.size = 12, this.ls = 0.12});
  final String text;
  final Color color;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final double size;
  final double ls;

  @override
  Widget build(BuildContext context) {
    final t = T(text, size: size, w: 800, ls: ls, color: color);
    return Padding(
      padding: padding,
      child: trailing == null ? t : Row(children: [Expanded(child: t), trailing!]),
    );
  }
}

/// The main button: 56 tall, a capsule of sapphire Liquid Glass.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.label,
      {super.key,
      this.onTap,
      this.icon,
      this.trailingArrow = false,
      this.height = 56,
      this.enabled = true,
      this.color,
      this.loading = false});
  final String label;
  final VoidCallback? onTap;
  final Widget? icon;
  final bool trailingArrow;
  final double height;
  final bool enabled;
  final Color? color;

  /// Shows a spinner in place of the label and ignores taps.
  final bool loading;

  @override
  Widget build(BuildContext context) {
    if (glassInPageOn) {
      // iOS 26: Apple's own tinted glass button
      return _GlassButton(
        kind: 'primary',
        label: label,
        height: height,
        icon: icon,
        enabled: enabled,
        loading: loading,
        arrow: trailingArrow,
        tint: color ?? const Color(0xF0234A80),
        onTap: onTap,
        fallback: _flutter,
      );
    }
    return _flutter(context);
  }

  Widget _flutter(BuildContext context) {
    return Tap(
      onTap: enabled && !loading ? onTap : null,
      // tinted Liquid Glass, like iOS 26's prominent buttons
      child: LiquidGlass(
        height: height,
        radius: height / 2,
        tint: !enabled ? const Color(0xE6939FB5) : (color ?? const Color(0xF0234A80)),
        shadow: enabled,
        child: loading
            ? Semantics(label: tr('{0}, working').replaceAll('{0}', tr(label)), child: const Center(child: CupertinoActivityIndicator(color: Colors.white)))
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[icon!, const SizedBox(width: 10)],
                  Flexible(child: T(label, size: 16, w: 700, color: Colors.white, maxLines: 1, ellipsis: true)),
                  if (trailingArrow) ...[
                    const SizedBox(width: 12),
                    Container(
                      width: 26,
                      height: 26,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: kWhite16),
                      child: const Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.white),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

/// A main or second button drawn by Apple (iOS 26), with its icon turned into
/// a picture for the native side; [fallback] where its width isn't bounded.
class _GlassButton extends StatefulWidget {
  const _GlassButton({
    required this.kind,
    required this.label,
    required this.height,
    required this.fallback,
    this.icon,
    this.enabled = true,
    this.loading = false,
    this.arrow = false,
    this.tint,
    this.fg,
    this.onTap,
  });
  final String kind;
  final String label;
  final double height;
  final Widget? icon;
  final bool enabled;
  final bool loading;
  final bool arrow;
  final Color? tint;
  final Color? fg;
  final VoidCallback? onTap;
  final Widget Function(BuildContext) fallback;

  @override
  State<_GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends State<_GlassButton> {
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        if (!c.hasBoundedWidth) return widget.fallback(context);
        final w = widget;
        return SettledNative(fallback: widget.fallback, native: (context) => SizedBox(
          height: w.height,
          child: Semantics(
            button: true,
            label: tr(w.label),
            child: NativeControl(
              kind: w.kind,
              label: tr(w.label),
              enabled: w.enabled,
              loading: w.loading,
              arrow: w.arrow,
              tint: w.tint,
              fg: w.fg,
              icon: controlIcon(w.icon, () {
                if (mounted) setState(() {});
              }),
              onTap: w.enabled && !w.loading ? w.onTap : null,
            ),
          ),
        ));
      });
}

/// The second button: a capsule of clear Liquid Glass.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton(this.label, {super.key, this.onTap, this.icon, this.height = 52, this.color = kSapphire});
  final String label;
  final VoidCallback? onTap;
  final Widget? icon;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => glassInPageOn
      ? _GlassButton(kind: 'secondary', label: label, height: height, icon: icon, fg: color, onTap: onTap, fallback: _flutter)
      : _flutter(context);

  Widget _flutter(BuildContext context) => Tap(
        onTap: onTap,
        // clear Liquid Glass
        child: LiquidGlass(
          height: height,
          radius: height / 2,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) ...[icon!, const SizedBox(width: 8)],
            Flexible(child: T(label, size: 16, w: 700, color: color, ellipsis: true)),
          ]),
        ),
      );
}

/// Text-only action ("I'll do this later").
class LinkButton extends StatelessWidget {
  const LinkButton(this.label, {super.key, this.onTap, this.size = 15, this.color = kSapphire});
  final String label;
  final VoidCallback? onTap;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        scale: 0.95,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          child: T(label, size: size, w: 700, color: color, align: TextAlign.center),
        ),
      );
}

/// The square white back button of the design's headers.
class BackSquare extends StatelessWidget {
  const BackSquare({super.key, this.onTap, this.dark = false, this.icon});
  final VoidCallback? onTap;
  final bool dark;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    if (glassHeaderHere(context)) {
      // iOS 26: the native glass bar draws it; this keeps its place
      final i = icon;
      final svg = i is Sv ? i.id : null;
      return GlassHeaderItems.at(
        HeaderButton(
          id: svg == null ? 'back' : 'b$svg',
          label: tr(svg == null ? 'Back' : (iconLabel(svg) ?? 'Back')),
          symbol: svg == null ? 'chevron.backward' : null,
          icon: svg,
          onTap: onTap ?? () => Navigator.of(context).maybePop(),
        ),
        dark: dark,
      );
    }
    return _flutter(context);
  }

  Widget _flutter(BuildContext context) => Tap(
        onTap: onTap ?? () => Navigator.of(context).maybePop(),
        scale: 0.92,
        label: 'Back',
        child: LiquidGlass(
          width: 44,
          height: 44,
          dark: dark,
          shape: BoxShape.circle,
          child: Center(
            child: icon ?? Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: dark ? Colors.white : kInk),
          ),
        ),
      );
}

/// Round initials avatar.
class Initials extends StatelessWidget {
  const Initials(this.text, {super.key, this.size = 40, this.bg = kSky, this.fg = kSapphire, this.fontSize, this.gradient, this.border});
  final String text;
  final double size;
  final Color bg;
  final Color fg;
  final double? fontSize;
  final Gradient? gradient;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: gradient == null ? bg : null, gradient: gradient, border: border),
        alignment: Alignment.center,
        child: T(text, size: fontSize ?? size * 0.32, w: 800, color: fg),
      );
}

/// Small rounded tag ("Rx", "Default", "Taken").
class Pill extends StatelessWidget {
  const Pill(this.text,
      {super.key, this.bg = kBlueTint, this.fg = kSapphire, this.size = 12, this.h = 24, this.icon, this.padX = 10, this.w = 700});
  final String text;
  final Color bg;
  final Color fg;
  final double size;
  final double h;
  final Widget? icon;
  final double padX;
  final int w;

  @override
  Widget build(BuildContext context) => Container(
        height: h,
        padding: EdgeInsets.symmetric(horizontal: padX),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[icon!, const SizedBox(width: 4)],
          T(text, size: size, w: w, color: fg),
        ]),
      );
}

/// iOS switch in the design's sapphire.
class NSwitch extends StatelessWidget {
  const NSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => glassInPageOn
      // iOS 26: Apple's own switch
      ? SettledNative(
          native: (_) => SizedBox(
            width: 64,
            height: 32,
            child: NativeControl(kind: 'switch', on: value, tint: kSapphire, onToggle: onChanged),
          ),
          fallback: _flutter,
        )
      : _flutter(context);

  Widget _flutter(BuildContext context) => CupertinoSwitch(
        value: value,
        activeTrackColor: kSapphire,
        inactiveTrackColor: kChipLine,
        onChanged: (v) {
          HapticFeedback.selectionClick();
          onChanged(v);
        },
      );
}

/// Rounded check box (navy when on).
class NCheck extends StatelessWidget {
  const NCheck({super.key, required this.value, this.onChanged, this.size = 22, this.radius = 7});
  final bool value;
  final ValueChanged<bool>? onChanged;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) => Semantics(
        checked: value,
        enabled: onChanged != null,
        child: GestureDetector(
        onTap: onChanged == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onChanged!(!value);
              },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: value ? kSapphire : Colors.white,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: value ? kSapphire : kDash, width: 1.5),
          ),
          child: value ? Icon(Icons.check_rounded, size: size * 0.7, color: Colors.white) : null,
        ),
      ),
      );
}

/// Radio ring (navy dot when on).
class NRadio extends StatelessWidget {
  const NRadio({super.key, required this.value, this.size = 22});
  final bool value;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          border: Border.all(color: value ? kSapphire : kDash, width: value ? 2 : 1.5),
        ),
        alignment: Alignment.center,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: value ? size * 0.5 : 0,
          height: value ? size * 0.5 : 0,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: kSapphire),
        ),
      );
}

/// A choice chip: filled navy when selected.
class Choice extends StatelessWidget {
  const Choice(this.label,
      {super.key, required this.selected, this.onTap, this.h = 38, this.radius = 999, this.padX = 16, this.leading, this.size = 14});
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final double h;
  final double radius;
  final double padX;
  final Widget? leading;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (glassInPageOn && leading == null) {
      // iOS 26: an Apple glass pill, sized to its words
      final text = tr(label);
      final tp = TextPainter(
        text: TextSpan(text: text, style: ts(size: size, w: 600)),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      return SettledNative(fallback: (_) => _flutter(), native: (_) => SizedBox(
        width: tp.width + padX * 2 + 4,
        height: h,
        child: NativeControl(
          kind: 'chip',
          label: text,
          fontAsset: 'assets/fonts/PlusJakartaSans-600.ttf',
          size: size,
          selected: selected,
          tint: kGlassSapphire,
          fg: kInk,
          radius: radius >= h / 2 ? 0 : radius,
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
        ),
      ));
    }
    return _flutter();
  }

  Widget _flutter() => Tap(
        scale: 0.95,
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        haptic: false,
        child: LiquidGlass(
          height: h,
          radius: radius,
          tint: selected ? kGlassSapphire : null,
          shadow: selected,
          padding: EdgeInsets.symmetric(horizontal: padX),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (leading != null) ...[leading!, const SizedBox(width: 6)],
            Flexible(child: T(label, size: size, w: 600, color: selected ? Colors.white : kInk, ellipsis: true)),
          ]),
        ),
      );
}

/// The bottom action area: the buttons float over the page, which blurs
/// and fades more and more towards the bottom edge (no slab behind them).
class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 14, 20, 0), this.color = kBg});
  final Widget child;
  final EdgeInsets padding;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context).bottom;
    return FloatingFooter(
      color: color,
      child: Padding(padding: padding.copyWith(bottom: padding.bottom + (safe > 0 ? safe : 20)), child: child),
    );
  }
}

/// A progressive blur behind floating bottom buttons: the page is sharp at
/// the top of the area and blurs and fades into [color] towards the bottom.
class FloatingFooter extends StatelessWidget {
  const FloatingFooter({super.key, required this.child, this.color = kBg});
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(
          child: IgnorePointer(
            child: Column(children: [
              // bands of growing blur, so there is no hard edge
              for (final (flex, sigma) in const [(2, 1.5), (2, 4.0), (3, 8.0), (5, 14.0)])
                Expanded(
                  flex: flex,
                  child: ClipRect(
                    child: BackdropFilter(filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma), child: const SizedBox.expand()),
                  ),
                ),
            ]),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [color.withValues(alpha: 0), color.withValues(alpha: 0.55), color.withValues(alpha: 0.85)],
                  stops: const [0, 0.45, 1],
                ),
              ),
            ),
          ),
        ),
        child,
      ]);
}

/// A native screen: real iOS scrolling with pull-to-refresh, a header that
/// turns into a frosted bar as content passes under it, and an optional
/// bottom action bar that floats above the content.
class NScreen extends StatefulWidget {
  const NScreen({
    super.key,
    required this.slivers,
    this.header,
    this.headerHeight = 0,
    this.bottom,
    this.bg = kBg,
    this.onRefresh,
    this.darkTop = false,
    this.topBg,
    this.extraBottom = 0,
    this.background,
    this.underStatusBar = false,
    this.dark = false,
  });

  /// A dark page (light status bar; the header frosts dark when scrolled).
  final bool dark;

  /// The first content runs up under the status bar (a hero that bleeds to
  /// the top); the status bar only gets a frosted backing once scrolled.
  final bool underStatusBar;

  /// The page content as slivers (use [box] to wrap plain widgets).
  final List<Widget> slivers;

  /// A header pinned at the top (the design's back button + title row).
  final Widget? header;
  final double headerHeight;
  final Widget? bottom;
  final Color bg;
  final Future<void> Function()? onRefresh;
  final bool darkTop;

  /// What paints under the status bar and pinned header before scrolling.
  final Color? topBg;

  /// Space kept free at the end of the content (for a floating bar).
  final double extraBottom;

  /// Decoration painted behind everything (design glows).
  final Widget? background;

  @override
  State<NScreen> createState() => _NScreenState();
}

class _NScreenState extends State<NScreen> {
  final ScrollController _c = ScrollController();
  final ValueNotifier<double> _collapse = ValueNotifier(0);
  bool _scrolled = false;

  bool get _collapsible => widget.header is TopBar && widget.headerHeight > kCollapsedHeader;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      if (!_c.hasClients) return;
      final s = _c.offset > 4;
      if (s != _scrolled) setState(() => _scrolled = s);
      if (_collapsible) _collapse.value = (_c.offset / (widget.headerHeight - kCollapsedHeader)).clamp(0.0, 1.0);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    _collapse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final kb = MediaQuery.viewInsetsOf(context).bottom;
    // Pages with a navy top keep a solid navy status bar while scrolling,
    // so nothing changes colour at the top as the page moves.
    final solidTop = widget.darkTop && widget.underStatusBar;
    final dark = widget.dark || (widget.darkTop && (!_scrolled || solidTop));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: widget.bg,
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            if (widget.background != null) Positioned.fill(child: widget.background!),
            PrimaryScrollController(
              controller: _c,
              child: CustomScrollView(
                controller: _c,
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverToBoxAdapter(child: SizedBox(height: widget.underStatusBar ? 0 : top + widget.headerHeight)),
                  if (widget.onRefresh != null)
                    CupertinoSliverRefreshControl(
                      onRefresh: () async {
                        HapticFeedback.mediumImpact();
                        await widget.onRefresh!();
                      },
                    ),
                  ...widget.slivers,
                  SliverToBoxAdapter(
                    child: SizedBox(
                        height: kb + widget.extraBottom + (widget.bottom == null ? MediaQuery.paddingOf(context).bottom + 24 : 120)),
                  ),
                ],
              ),
            ),
            if (widget.header != null)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ValueListenableBuilder<double>(
                  valueListenable: _collapse,
                  builder: (_, t, child) => _FrostedHeader(
                    scrolled: _scrolled,
                    dark: widget.dark,
                    top: top,
                    height: _collapsible ? lerpDouble(widget.headerHeight, kCollapsedHeader, t)! : widget.headerHeight,
                    // Over a backdrop the header is clear until the page scrolls,
                    // so nothing paints a band across the backdrop or the content.
                    color: widget.topBg ?? (widget.background != null ? kBg.withAlpha(0) : widget.bg),
                    child: HeaderCollapse(t: t, child: child!),
                  ),
                  child: widget.header!,
                ),
              )
            else if (solidTop)
              Positioned(top: 0, left: 0, right: 0, height: top, child: ColoredBox(color: widget.topBg ?? kNavyDeep))
            else
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: top,
                child: _FrostedHeader(
                  scrolled: _scrolled,
                  dark: widget.dark,
                  top: top,
                  height: 0,
                  // the native glass header's buttons (44 pt) sit just below
                  // the status bar: the soft edge reaches under them too
                  edge: 52,
                  color: widget.underStatusBar ? kBlack00 : (widget.topBg ?? widget.bg),
                  child: const SizedBox(),
                ),
              ),
            if (widget.bottom != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: kb,
                child: kb > 0 ? MediaQuery.removePadding(context: context, removeBottom: true, child: widget.bottom!) : widget.bottom!,
              ),
          ],
        ),
      ),
    );
  }
}

class _FrostedHeader extends StatelessWidget {
  const _FrostedHeader(
      {required this.scrolled,
      required this.top,
      required this.height,
      required this.color,
      required this.child,
      this.dark = false,
      this.edge = 0});
  final bool scrolled;

  /// Extra height for the soft edge only, under buttons that are not part
  /// of [child], such as the native glass header's.
  final double edge;
  final bool dark;
  final double top;
  final double height;
  final Color color;
  final Widget child;

  /// How far below the header the soft edge fades out.
  static const _fade = 28.0;

  @override
  Widget build(BuildContext context) {
    // Before scrolling: the page's own colour. Once scrolled: no bar and no
    // line, but the iOS soft edge: the content blurs and fades under the
    // status bar and header, strongest at the top and gone just below.
    return Stack(clipBehavior: Clip.none, children: [
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: top + height + edge + _fade,
        child: IgnorePointer(
          child: AnimatedOpacity(
            opacity: scrolled ? 1 : 0,
            duration: const Duration(milliseconds: 220),
            child: _SoftEdge(tint: dark ? const Color(0xFF0D1E36) : kBg),
          ),
        ),
      ),
      AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: EdgeInsets.only(top: top),
        color: scrolled ? color.withAlpha(0) : color,
        child: SizedBox(height: height, child: child),
      ),
    ]);
  }
}

/// A progressive blur from the top edge down: bands of falling blur, so there
/// is no hard edge, under a tint that fades from mostly opaque to clear.
/// The same idea as [FloatingFooter], upside down.
class _SoftEdge extends StatelessWidget {
  const _SoftEdge({required this.tint});
  final Color tint;

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        Column(children: [
          for (final (flex, sigma) in const [(4, 18.0), (3, 10.0), (2, 5.0), (2, 2.0), (1, 0.8)])
            Expanded(
              flex: flex,
              child: ClipRect(
                child: BackdropFilter(filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma), child: const SizedBox.expand()),
              ),
            ),
        ]),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [tint.withValues(alpha: 0.82), tint.withValues(alpha: 0.5), tint.withValues(alpha: 0)],
              stops: const [0, 0.55, 1],
            ),
          ),
        ),
      ]);
}

/// Wraps a plain widget as a sliver with the screen's side margins.
Widget box(Widget child, {double l = 20, double r = 20, double t = 0, double b = 0}) =>
    SliverPadding(padding: EdgeInsets.fromLTRB(l, t, r, b), sliver: SliverToBoxAdapter(child: child));

/// Vertical stack with a fixed gap.
class VStack extends StatelessWidget {
  const VStack(this.children, {super.key, this.gap = 0, this.cross = CrossAxisAlignment.stretch});
  final List<Widget> children;
  final double gap;
  final CrossAxisAlignment cross;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: cross,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: gap), children[i]],
        ],
      );
}

/// Horizontal row with a fixed gap.
class HStack extends StatelessWidget {
  const HStack(this.children, {super.key, this.gap = 0, this.cross = CrossAxisAlignment.center, this.main = MainAxisAlignment.start});
  final List<Widget> children;
  final double gap;
  final CrossAxisAlignment cross;
  final MainAxisAlignment main;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: cross,
        mainAxisAlignment: main,
        children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(width: gap), children[i]],
        ],
      );
}

/// A sheet whose body scrolls as one piece.
Future<T?> showNSheet<T>(BuildContext context, Widget Function(BuildContext) builder, {String? title}) => showAppSheet<T>(
      context,
      title: title,
      color: Colors.white,
      builder: (c, sc) => SingleChildScrollView(controller: sc, child: builder(c)),
    );

/// A short confirmation toast (native snack, floating). With [action] it
/// stays longer and carries a button ("Your report is ready · View").
void toast(BuildContext context, String message, {String? action, VoidCallback? onAction}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _toastEntry?.remove();
  late OverlayEntry entry;
  void done() {
    if (_toastEntry == entry) _toastEntry = null;
    if (entry.mounted) entry.remove();
  }

  entry = OverlayEntry(
      builder: (_) => _Toast(message,
          action: action,
          onAction: onAction == null
              ? null
              : () {
                  done();
                  onAction();
                },
          onDone: done));
  _toastEntry = entry;
  overlay.insert(entry);
}

OverlayEntry? _toastEntry;

/// A dark pill that rises above the tab bar, stays a moment and fades away.
class _Toast extends StatefulWidget {
  const _Toast(this.message, {required this.onDone, this.action, this.onAction});
  final String message;
  final VoidCallback onDone;
  final String? action;
  final VoidCallback? onAction;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));

  @override
  void initState() {
    super.initState();
    _c.forward();
    Future<void>.delayed(Duration(milliseconds: widget.action == null ? 2200 : 6000), () async {
      if (!mounted) return;
      await _c.reverse();
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return Positioned(
      left: 24,
      right: 24,
      bottom: MediaQuery.paddingOf(context).bottom + 96,
      child: IgnorePointer(
        ignoring: widget.action == null,
        child: FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(a),
            child: Center(
              child: Material(
                type: MaterialType.transparency,
                child: Container(
                  padding: EdgeInsets.fromLTRB(18, widget.action == null ? 13 : 6, widget.action == null ? 18 : 6, widget.action == null ? 13 : 6),
                  decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(16), boxShadow: [sh(0, 10, 28, kInk25)]),
                  child: widget.action == null
                      ? T(widget.message, size: 14, w: 700, color: Colors.white, align: TextAlign.center)
                      : Row(mainAxisSize: MainAxisSize.min, children: [
                          Flexible(child: T(widget.message, size: 14, w: 700, color: Colors.white)),
                          const SizedBox(width: 6),
                          TextButton(
                            onPressed: widget.onAction,
                            style: TextButton.styleFrom(foregroundColor: const Color(0xFF8FD0FF), minimumSize: const Size(48, 44)),
                            child: T(widget.action!, size: 14, w: 800, color: const Color(0xFF8FD0FF)),
                          ),
                        ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades and lifts its child in once, after [delay] (the design's entrance).
class FadeIn extends StatefulWidget {
  const FadeIn({super.key, required this.child, this.delay = Duration.zero, this.dy = 14, this.ms = 500});
  final Widget child;
  final Duration delay;
  final double dy;
  final int ms;

  @override
  State<FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<FadeIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: widget.ms));
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: const Cubic(.2, .8, .2, 1));

  @override
  void initState() {
    super.initState();
    if (motionOff) {
      _c.value = 1;
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        child: widget.child,
        builder: (_, child) => Opacity(
          opacity: _a.value,
          child: Transform.translate(offset: Offset(0, widget.dy * (1 - _a.value)), child: child),
        ),
      );
}

/// Gentle endless up-and-down float (the mascot's idle motion).
class Bob extends StatefulWidget {
  const Bob({super.key, required this.child, this.dy = 6, this.ms = 3400, this.rotate = 0.026});
  final Widget child;
  final double dy;
  final int ms;
  final double rotate;

  @override
  State<Bob> createState() => _BobState();
}

class _BobState extends State<Bob> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: widget.ms));

  @override
  void initState() {
    super.initState();
    if (!motionOff) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) {
          final t = _c.value * 2 * 3.141592653589793;
          return Transform.translate(
            offset: Offset(0, -widget.dy * (0.5 - 0.5 * _cos(t))),
            child: Transform.rotate(angle: -widget.rotate * _sin(t), alignment: const Alignment(0, 0.8), child: child),
          );
        },
      );
}

double _sin(double x) => math.sin(x);
double _cos(double x) => math.cos(x);

/// An expanding ring that fades out, again and again (the Swara button).
class PulseRing extends StatefulWidget {
  const PulseRing({super.key, required this.size, this.color = kTeal, this.ms = 2200});
  final double size;
  final Color color;
  final int ms;

  @override
  State<PulseRing> createState() => _PulseRingState();
}

class _PulseRingState extends State<PulseRing> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: widget.ms));

  @override
  void initState() {
    super.initState();
    if (!motionOff) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final v = Curves.easeOut.transform(_c.value);
          return Transform.scale(
            scale: 1 + 0.55 * v,
            child: Opacity(
              opacity: motionOff ? 0 : 0.55 * (1 - v),
              child: Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: widget.color, width: 2)),
              ),
            ),
          );
        },
      );
}

/// Off in tests (and when the system asks for reduced motion).
/// When a field gets focus the page scrolls it this far clear of the
/// keyboard, so it sits above any bottom bar too.
const kFieldScrollPadding = EdgeInsets.fromLTRB(20, 24, 20, 150);

/// True in tests, or when the phone asks for reduced motion.
bool reducedMotion(BuildContext context) => motionOff || (MediaQuery.maybeOf(context)?.disableAnimations ?? false);

bool motionOff = const bool.fromEnvironment('FLUTTER_TEST') || _isTest();
bool _isTest() {
  try {
    return io.Platform.environment.containsKey('FLUTTER_TEST');
  } catch (_) {
    return false;
  }
}

/// The family's avatars as the design colours them.
Widget personAvatar(String name, {double size = 40, double? fontSize}) {
  final first = name.split(' ').first;
  final ini = name.split(' ').where((e) => e.isNotEmpty).map((e) => e[0]).take(2).join().toUpperCase();
  final text = ini.length == 1 && name.contains(' ') ? ini : (ini.length > 2 ? ini.substring(0, 2) : ini);
  switch (first) {
    case 'Ananya':
    case 'You':
      return Initials(text.isEmpty ? 'AS' : text,
          size: size,
          fontSize: fontSize,
          fg: Colors.white,
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kAzure, kSapphire]));
    case 'Sunita':
    case 'Maa':
      return Initials(text.isEmpty ? 'SS' : text, size: size, fontSize: fontSize, bg: kTealPale, fg: kInk);
    default:
      return Initials(text.isEmpty ? 'RS' : text, size: size, fontSize: fontSize);
  }
}

/// An endless left-to-right sheen across a bar (an in-progress step).
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.height, this.radius = 3, this.base = kTeal25, this.peak = kTeal});
  final double height;
  final double radius;
  final Color base;
  final Color peak;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void initState() {
    super.initState();
    if (!motionOff) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final x = -1.5 + 3 * _c.value;
          return Container(
            height: widget.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              gradient: LinearGradient(
                begin: Alignment(x - 1, 0),
                end: Alignment(x + 1, 0),
                colors: [widget.base, widget.peak, widget.base],
              ),
            ),
          );
        },
      );
}

/// A grouped list card (the design's settings blocks): rows separated by
/// inset hairlines.
class NGroup extends StatelessWidget {
  const NGroup(this.rows, {super.key, this.title, this.inset = 68});
  final List<Widget> rows;
  final String? title;
  final double inset;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (title != null) Padding(padding: const EdgeInsets.fromLTRB(4, 0, 0, 8), child: Label(title!)),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 4),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: cardShadow),
          child: Column(children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Container(height: 1, margin: EdgeInsets.only(left: inset, right: 16), color: kLine),
              rows[i],
            ],
          ]),
        ),
      ]);
}

/// A list row: icon tile, title and subtitle, something on the right. Pressing
/// it highlights the row as iOS table cells do.
class NRow extends StatefulWidget {
  const NRow(
      {super.key,
      this.icon,
      this.leading,
      required this.title,
      this.sub,
      this.trailing,
      this.onTap,
      this.chevron = false,
      this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12)});
  final String? icon;
  final Widget? leading;
  final String title;
  final String? sub;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool chevron;
  final EdgeInsets padding;

  @override
  State<NRow> createState() => _NRowState();
}

class _NRowState extends State<NRow> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final lead = widget.leading ??
        (widget.icon == null
            ? null
            : Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(12)),
                child: Center(child: Sv(widget.icon!, size: 19, color: kSapphire)),
              ));
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap == null
          ? null
          : () {
              HapticFeedback.lightImpact();
              widget.onTap!();
            },
      child: AnimatedContainer(
        duration: Duration(milliseconds: _down ? 40 : 260),
        color: _down ? kLine : const Color(0x00EEF2F7),
        padding: widget.padding,
        child: Row(children: [
          if (lead != null) ...[lead, const SizedBox(width: 12)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(widget.title, size: 15, w: 700),
              if (widget.sub != null) T(widget.sub!, size: 13, color: kSub),
            ]),
          ),
          if (widget.trailing != null) widget.trailing!,
          if (widget.chevron) const Sv('k619d45', size: 18, color: kFaint),
        ]),
      ),
    );
  }
}

/// A native iOS confirm dialog. Returns true when confirmed.
Future<bool> confirm(BuildContext context, String title, String message, {String ok = 'OK', bool destructive = false}) async {
  HapticFeedback.mediumImpact();
  if (nativeDialogsOn) {
    final i = await nativeAlert(tr(title), tr(message), [
      NativeAction(tr('Cancel'), cancel: true),
      NativeAction(tr(ok), destructive: destructive, preferred: !destructive),
    ]);
    if (i != null) return i == 1;
  }
  final r = await showCupertinoDialog<bool>(
    context: context,
    builder: (c) => CupertinoAlertDialog(
      title: Text(tr(title)),
      content: Text(tr(message)),
      actions: [
        CupertinoDialogAction(onPressed: () => Navigator.of(c).pop(false), child: Text(tr('Cancel'))),
        CupertinoDialogAction(
            isDestructiveAction: destructive, isDefaultAction: !destructive, onPressed: () => Navigator.of(c).pop(true), child: Text(tr(ok))),
      ],
    ),
  );
  return r ?? false;
}

/// A box with a layered background, as CSS draws `background: radial(...),
/// linear(...)`: [overlay] sits on [base], both under the content.
class Layered extends StatelessWidget {
  const Layered(
      {super.key,
      required this.base,
      required this.overlay,
      required this.child,
      this.padding = EdgeInsets.zero,
      this.clipBehavior = Clip.none,
      this.constraints});
  final BoxDecoration base;
  final Decoration overlay;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Clip clipBehavior;
  final BoxConstraints? constraints;

  @override
  Widget build(BuildContext context) => Container(
        constraints: constraints,
        decoration: base,
        clipBehavior: clipBehavior == Clip.none && base.borderRadius != null ? Clip.antiAlias : clipBehavior,
        child: Stack(children: [
          Positioned.fill(child: DecoratedBox(decoration: overlay)),
          Padding(padding: padding, child: child),
        ]),
      );
}

/// Height a [TopBar] header shrinks to once the page scrolls.
const kCollapsedHeader = 60.0;

/// How far the pinned header has collapsed (0 = full, 1 = compact).
class HeaderCollapse extends InheritedWidget {
  const HeaderCollapse({super.key, required this.t, required super.child});
  final double t;

  static double of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<HeaderCollapse>()?.t ?? 0;

  @override
  bool updateShouldNotify(HeaderCollapse old) => old.t != t;
}

/// The back button, title and actions of a pushed page. Inside [NScreen]
/// the title shrinks and the subtitle folds away as the page scrolls.
class TopBar extends StatelessWidget {
  const TopBar(
      {super.key,
      this.title,
      this.sub,
      this.actions = const [],
      this.onBack,
      this.dark = false,
      this.titleSize = 22,
      this.back = true,
      this.center,
      this.glass = true});
  final String? title;
  final String? sub;
  final List<Widget> actions;
  final VoidCallback? onBack;
  final bool dark;
  final double titleSize;
  final bool back;
  final Widget? center;

  /// On iOS 26, the back button and icon actions go into the native glass
  /// bar ([GlassHeaderItems]) and morph from page to page; their places here
  /// stay empty.
  final bool glass;

  @override
  Widget build(BuildContext context) {
    if (glass && (back || actions.any((a) => a is IconSquare && a.onTap != null)) && glassHeaderHere(context)) {
      return _glass(context);
    }
    final t = HeaderCollapse.of(context);
    final size = lerpDouble(titleSize, 17, t)!;
    return ClipRect(
      child: OverflowBox(
        minHeight: 0,
        maxHeight: double.infinity,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            if (back) ...[BackSquare(onTap: onBack, dark: dark), const SizedBox(width: 12)],
            Expanded(
              child: center ??
                  Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (title != null) T(title!, size: size, w: 800, ls: -0.02, color: dark ? Colors.white : kInk, ellipsis: true),
                    if (sub != null)
                      ClipRect(
                        child: Align(
                          alignment: Alignment.topLeft,
                          heightFactor: 1 - t,
                          child: Opacity(
                            opacity: (1 - t * 1.6).clamp(0.0, 1.0),
                            child: T(sub!, size: 14, color: dark ? kOnDark : kSub, ellipsis: true),
                          ),
                        ),
                      ),
                  ]),
            ),
            for (final a in actions) ...[const SizedBox(width: 10), a],
          ]),
        ),
      ),
    );
  }
}

extension on TopBar {
  Widget _glass(BuildContext context) {
    final t = HeaderCollapse.of(context);
    final size = lerpDouble(titleSize, 17, t)!;
    final trailing = <HeaderButton>[];
    final row = <Widget>[];
    for (final a in actions) {
      if (a is IconSquare && a.onTap != null) {
        trailing.add(HeaderButton(id: 'a${trailing.length}${a.icon}', icon: a.icon, label: tr(a.label ?? iconLabel(a.icon) ?? ''), badge: a.badge, onTap: a.onTap!));
        row.addAll([const SizedBox(width: 10), const SizedBox(width: 44, height: 44)]);
      } else {
        row.addAll([const SizedBox(width: 10), a]);
      }
    }
    // The buttons stay put at the top of the header (the native bar doesn't
    // move as the header collapses), so the row sits at the top here too.
    return Stack(children: [
      GlassHeaderItems(
        leading: [if (back) HeaderButton.back(onBack ?? () => Navigator.of(context).maybePop())],
        trailing: trailing,
        centerY: 30,
        dark: dark,
      ),
      Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            if (back) ...[const SizedBox(width: 44, height: 44), const SizedBox(width: 12)],
            Expanded(
              child: center ??
                  Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (title != null) T(title!, size: size, w: 800, ls: -0.02, color: dark ? Colors.white : kInk, ellipsis: true),
                    if (sub != null)
                      ClipRect(
                        child: Align(
                          alignment: Alignment.topLeft,
                          heightFactor: 1 - t,
                          child: Opacity(
                            opacity: (1 - t * 1.6).clamp(0.0, 1.0),
                            child: T(sub!, size: 14, color: dark ? kOnDark : kSub, ellipsis: true),
                          ),
                        ),
                      ),
                  ]),
            ),
            ...row,
          ]),
        ),
      ),
    ]);
  }
}

/// Spoken names for icon-only buttons, so VoiceOver never says just "button".
const _iconLabels = {
  'k09c17d': 'Back',
  'k51d503': 'Search',
  'k3faba0': 'Search',
  'k74686c': 'Share',
  'k7b58aa': 'Settings',
  'kb52136': 'Add family member',
  'k68cde8': 'Help',
  'kdcb30b': 'Download',
  'ke49345': 'Notification settings',
  'kfe8507': 'Notification settings',
  'ke5061a': 'Cart',
  'k983d2c': 'Delete',
  'kbc0e00': 'Clear',
};

String? iconLabel(String icon) => _iconLabels[icon];

/// A round Liquid Glass icon button (header actions).
class IconSquare extends StatelessWidget {
  const IconSquare(this.icon, {super.key, this.onTap, this.dark = false, this.badge = false, this.size = 20, this.label, this.header = false});
  final String icon;
  final VoidCallback? onTap;
  final bool dark;
  final bool badge;
  final double size;

  /// VoiceOver label; defaults to a name for the icon.
  final String? label;

  /// In a page's own header (not a [TopBar]): on iOS 26 the native glass bar
  /// draws it.
  final bool header;

  @override
  Widget build(BuildContext context) {
    final tap = onTap;
    if (header && tap != null && glassHeaderHere(context)) {
      return GlassHeaderItems.at(
        HeaderButton(id: 'i$icon', icon: icon, label: tr(label ?? iconLabel(icon) ?? ''), badge: badge, onTap: tap),
        dark: dark,
      );
    }
    return _flutter();
  }

  Widget _flutter() => Tap(
        label: label ?? iconLabel(icon),
        scale: 0.92,
        onTap: onTap,
        child: LiquidGlass(
          width: 44,
          height: 44,
          dark: dark,
          shape: BoxShape.circle,
          child: Stack(children: [
            Center(child: Sv(icon, size: size, color: dark ? Colors.white : kInk)),
            if (badge)
              Positioned(
                top: 10,
                right: 10,
                child: Container(width: 8, height: 8, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFE5484D))),
              ),
          ]),
        ),
      );
}

/// The floating Swara button: mascot avatar with a pulse, label beside it.
class SwaraPill extends StatelessWidget {
  const SwaraPill(this.label, {super.key, this.sub, this.onTap, this.height = 52, this.online = false});
  final String label;

  /// Shows a green "online" dot on the avatar.
  final bool online;
  final String? sub;
  final VoidCallback? onTap;
  final double height;

  @override
  Widget build(BuildContext context) => FadeIn(
        delay: const Duration(milliseconds: 300),
        dy: 16,
        child: Tap(
          onTap: onTap,
          child: LiquidGlass(
            height: height,
            tint: kGlassNavy,
            padding: EdgeInsets.fromLTRB(sub == null ? 6 : 8, 0, sub == null ? 18 : 20, 0),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                width: 40,
                height: 40,
                child: Stack(clipBehavior: Clip.none, children: [
                  const PulseRing(size: 40),
                  Container(
                    width: 40,
                    height: 40,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const RadialGradient(center: Alignment(0, -0.4), colors: [Colors.white, kIce]),
                      border: Border.all(color: kWhite90, width: 2),
                    ),
                    child: OverflowBox(
                      maxWidth: 64,
                      maxHeight: 64,
                      alignment: const Alignment(0, -0.2),
                      child: img('1a667929f10626ea018fb26116d3d21f.png', w: 64, h: 64),
                    ),
                  ),
                  if (online)
                    Positioned(
                      right: -1,
                      bottom: 1,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: kOnline, border: Border.all(color: kSapphire, width: 2)),
                      ),
                    ),
                ]),
              ),
              SizedBox(width: sub == null ? 9 : 10),
              Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(label, size: sub == null ? 14 : 15, w: 800, color: Colors.white, lh: 1.1),
                if (sub != null) ...[const SizedBox(height: 2), T(sub!, size: 11, w: 600, color: kTeal, lh: 1.1)],
              ]),
            ]),
          ),
        ),
      );
}

/// An expanding section ("About this medicine"): animated open and close.
class Expand extends StatefulWidget {
  const Expand({super.key, required this.title, required this.child, this.open = false, this.header, this.headerHeight = 54});
  final String title;
  final Widget? header;
  final double headerHeight;
  final Widget child;
  final bool open;

  @override
  State<Expand> createState() => _ExpandState();
}

class _ExpandState extends State<Expand> {
  late bool _open = widget.open;

  @override
  Widget build(BuildContext context) => Card2(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _open = !_open);
            },
            child: SizedBox(
              height: widget.headerHeight,
              child: Row(children: [
                Expanded(child: widget.header ?? T(widget.title, size: 15, w: 700)),
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  child: const Sv('kc52237', size: 18, color: kSub),
                ),
              ]),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child:
                _open ? Padding(padding: const EdgeInsets.only(bottom: 16), child: widget.child) : const SizedBox(width: double.infinity),
          ),
        ]),
      );
}

/// The bottom action bar: its buttons float over a blur that fades into the
/// page (see [FloatingFooter]).
class SheetBar extends StatelessWidget {
  const SheetBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context).bottom;
    return FloatingFooter(
      child: Padding(padding: EdgeInsets.fromLTRB(20, 22, 20, safe > 0 ? safe : 22), child: child),
    );
  }
}
