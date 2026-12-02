import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kit.dart';

/// A labelled text field in the design's style (white, 52px, rounded).
class NField extends StatelessWidget {
  const NField(
      {super.key,
      required this.label,
      required this.controller,
      this.hint,
      this.keyboard,
      this.formatters,
      this.maxLines = 1,
      this.autofocus = false,
      this.onChanged,
      this.prefix});
  final String label;
  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboard;
  final List<TextInputFormatter>? formatters;
  final int maxLines;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final String? prefix;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(left: 2, bottom: 6), child: T(label, size: 13, w: 700, color: kSub)),
        Container(
          constraints: BoxConstraints(minHeight: maxLines == 1 ? 52 : 88),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration:
              BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kBorder, width: 1.5)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (prefix != null) ...[T(prefix!, size: 15, w: 700, color: kSub), const SizedBox(width: 8)],
            Expanded(
              child: Material(
                type: MaterialType.transparency,
                child: TextField(
                  scrollPadding: kFieldScrollPadding,
                  controller: controller,
                  autofocus: autofocus,
                  keyboardType: keyboard,
                  inputFormatters: formatters,
                  maxLines: maxLines,
                  minLines: 1,
                  onChanged: onChanged,
                  cursorColor: kSapphire,
                  textCapitalization: keyboard == null ? TextCapitalization.sentences : TextCapitalization.none,
                  style: ts(size: 15, w: 600),
                  decoration: InputDecoration.collapsed(hintText: hint, hintStyle: ts(size: 15, color: kMuted)),
                ),
              ),
            ),
          ]),
        ),
      ]);
}

/// A modal sheet with a title, scrollable body and a primary action,
/// lifted above the keyboard.
Future<V?> showFormSheet<V>(BuildContext context,
    {required String title,
    required Widget Function(BuildContext, StateSetter) body,
    required String action,
    required V? Function() onDone}) {
  return showNSheet<V>(
    context,
    (c) => StatefulBuilder(
      builder: (c, set) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.paddingOf(c).bottom + 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            T(title, size: 20, w: 800, ls: -0.02),
            const SizedBox(height: 16),
            body(c, set),
            const SizedBox(height: 20),
            PrimaryButton(action, onTap: () {
              final r = onDone();
              if (r != null) Navigator.of(c).pop(r);
            }),
          ]),
        ),
      ),
    ),
  );
}
