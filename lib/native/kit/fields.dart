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
      this.prefix,
      this.autofill});
  final String label;
  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboard;
  final List<TextInputFormatter>? formatters;
  final int maxLines;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final String? prefix;

  /// What iOS may fill in from the user's own card (AutofillHints.*).
  final List<String>? autofill;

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
                  autofillHints: autofill,
                  inputFormatters: formatters,
                  maxLines: maxLines,
                  minLines: 1,
                  onChanged: onChanged,
                  cursorColor: kSapphire,
                  textCapitalization: keyboard == null ? TextCapitalization.sentences : TextCapitalization.none,
                  style: ts(size: 15, w: 600),
                  decoration: InputDecoration.collapsed(hintText: trn(hint), hintStyle: ts(size: 15, color: kMuted)),
                ),
              ),
            ),
          ]),
        ),
      ]);
}

/// A form in a sheet: title, scrolling fields and a primary action that
/// stays above the keyboard.
Future<V?> showFormSheet<V>(BuildContext context,
    {required String title,
    required Widget Function(BuildContext, StateSetter) body,
    required String action,
    required V? Function() onDone}) {
  return showAppSheet<V>(
    context,
    title: title,
    builder: (c, sc) => StatefulBuilder(
      builder: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: SheetList(controller: sc, padding: const EdgeInsets.fromLTRB(20, 4, 20, 20), children: [body(c, set)]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
              20, 8, 20, 16 + (MediaQuery.viewInsetsOf(c).bottom > 0 ? MediaQuery.viewInsetsOf(c).bottom : MediaQuery.paddingOf(c).bottom)),
          child: PrimaryButton(action, onTap: () {
            final r = onDone();
            if (r != null) Navigator.of(c).pop(r);
          }),
        ),
      ]),
    ),
  );
}
