import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n.dart';
import 'kit.dart';

/// Back, then a glass search field that opens with the keyboard up. The
/// footer's search bar opens a screen headed by this on Orders and Records.
class SearchHeader extends StatelessWidget {
  const SearchHeader({super.key, required this.controller, required this.hint, required this.onChanged});
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  static const height = 80.0;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
        child: Row(children: [
          const BackSquare(),
          const SizedBox(width: 10),
          Expanded(
            child: LiquidGlass(
              height: 48,
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
              child: Row(children: [
                const Sv('k058f30', size: 19, color: kSub),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    scrollPadding: kFieldScrollPadding,
                    controller: controller,
                    autofocus: true,
                    onChanged: onChanged,
                    textInputAction: TextInputAction.search,
                    style: ts(size: 16),
                    cursorColor: kSapphire,
                    decoration: InputDecoration.collapsed(hintText: tr(hint), hintStyle: ts(size: 16, color: kMuted)),
                  ),
                ),
                if (controller.text.isNotEmpty)
                  Tap(
                    scale: 0.88,
                    label: 'Clear search',
                    onTap: () {
                      HapticFeedback.selectionClick();
                      controller.clear();
                      onChanged('');
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(7),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: kBlueTint),
                        child: const Center(child: Sv('kbc0e00', size: 14, color: kBody)),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      );
}
