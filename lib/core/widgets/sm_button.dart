import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';

enum SmButtonKind { primary, secondary, ghost }

/// The SarvaMed button. Primary 56px, secondary 52px, ghost 48px; press
/// scales to 0.97. One primary button per screen.
class SmButton extends StatefulWidget {
  const SmButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = SmButtonKind.primary,
    this.loading = false,
    this.leading,
    this.expand = true,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final SmButtonKind kind;
  final bool loading;
  final Widget? leading;
  final bool expand;

  bool get enabled => onPressed != null && !loading;

  @override
  State<SmButton> createState() => _SmButtonState();
}

class _SmButtonState extends State<SmButton> {
  bool _down = false;

  double get _height => switch (widget.kind) {
        SmButtonKind.primary => SmSize.buttonPrimary,
        SmButtonKind.secondary => SmSize.buttonSecondary,
        SmButtonKind.ghost => SmSize.buttonGhost,
      };

  Color get _textColor {
    if (!widget.enabled && !widget.loading) {
      return widget.kind == SmButtonKind.primary
          ? Colors.white
          : SmColors.textMuted;
    }
    return switch (widget.kind) {
      SmButtonKind.primary => Colors.white,
      SmButtonKind.secondary => SmColors.sapphire,
      SmButtonKind.ghost => SmColors.textSecondary,
    };
  }

  BoxDecoration _decoration() {
    final disabled = widget.onPressed == null && !widget.loading;
    switch (widget.kind) {
      case SmButtonKind.primary:
        if (disabled) {
          return BoxDecoration(
            color: SmColors.controlOff,
            borderRadius: BorderRadius.circular(SmRadius.button),
          );
        }
        return BoxDecoration(
          gradient: SmColors.primaryButton,
          borderRadius: BorderRadius.circular(SmRadius.button),
          boxShadow: SmShadows.primaryButton,
        );
      case SmButtonKind.secondary:
        return BoxDecoration(
          color: SmColors.infoTint,
          borderRadius: BorderRadius.circular(SmRadius.button),
          border: Border.all(color: SmColors.chipBorder),
        );
      case SmButtonKind.ghost:
        return BoxDecoration(
          borderRadius: BorderRadius.circular(SmRadius.button),
        );
    }
  }

  void _set(bool v) {
    if (!widget.enabled || _down == v) return;
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final reduced = SmMotion.reduced(context);
    final label = Text(
      widget.label,
      style: SmText.button.copyWith(color: _textColor),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    final Widget content = widget.loading
        ? SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              valueColor: AlwaysStoppedAnimation<Color>(_textColor),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.leading != null) ...[
                widget.leading!,
                const SizedBox(width: SmSpace.s8),
              ],
              Flexible(child: label),
            ],
          );

    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.enabled ? widget.onPressed : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.enabled
            ? () {
                HapticFeedback.lightImpact();
                widget.onPressed?.call();
              }
            : null,
        child: AnimatedScale(
          scale: _down && !reduced ? SmMotion.pressScale : 1,
          duration: reduced ? Duration.zero : SmMotion.press,
          curve: Curves.easeOut,
          child: Container(
            height: _height,
            constraints: const BoxConstraints(minWidth: SmSize.minTouch),
            padding: const EdgeInsets.symmetric(horizontal: SmSpace.s24),
            decoration: _decoration(),
            alignment: Alignment.center,
            width: widget.expand ? double.infinity : null,
            child: content,
          ),
        ),
      ),
    );
  }
}
