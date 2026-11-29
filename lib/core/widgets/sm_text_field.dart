import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';

/// Labelled text field: 14px corners, 1px input border, 2px sapphire focus.
class SmTextField extends StatelessWidget {
  const SmTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.errorText,
    this.helperText,
    this.keyboardType,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.prefix,
    this.maxLength,
    this.autofocus = false,
    this.textAlign = TextAlign.start,
    this.textInputAction,
    this.autofillHints,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? errorText;
  final String? helperText;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Widget? prefix;
  final int? maxLength;
  final bool autofocus;
  final TextAlign textAlign;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;

  OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(SmRadius.input),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: SmText.small.copyWith(fontWeight: FontWeight.w700, color: SmColors.textStrong)),
        const SizedBox(height: SmSpace.s8),
        TextField(
          controller: controller,
          autofocus: autofocus,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          maxLength: maxLength,
          textAlign: textAlign,
          textInputAction: textInputAction,
          autofillHints: autofillHints,
          style: SmText.bodyStrong.copyWith(color: SmColors.textPrimary, fontSize: 16),
          cursorColor: SmColors.sapphire,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: SmText.body.copyWith(color: SmColors.textMuted),
            counterText: '',
            prefixIcon: prefix == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(left: SmSpace.s16, right: SmSpace.s8),
                    child: prefix,
                  ),
            prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
            filled: true,
            fillColor: SmColors.surface,
            contentPadding: const EdgeInsets.symmetric(horizontal: SmSpace.s16, vertical: 17),
            enabledBorder: _border(hasError ? SmColors.dangerText : SmColors.inputBorder, 1),
            focusedBorder: _border(hasError ? SmColors.dangerText : SmColors.sapphire, 2),
            errorBorder: _border(SmColors.dangerText, 1),
            focusedErrorBorder: _border(SmColors.dangerText, 2),
          ),
        ),
        if (hasError || helperText != null) ...[
          const SizedBox(height: SmSpace.s8),
          Text(
            errorText ?? helperText!,
            style: SmText.small.copyWith(
              color: hasError ? SmColors.dangerText : SmColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}
