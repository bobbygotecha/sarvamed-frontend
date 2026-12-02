import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/device/contacts.dart';
import 'kit.dart';

/// A searchable sheet of the phone's contacts. Returns the one tapped.
Future<PhoneContact?> pickContact(BuildContext context, List<PhoneContact> contacts) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<PhoneContact>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: kBg,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => FractionallySizedBox(heightFactor: 0.92, child: _ContactSheet(contacts)),
  );
}

class _ContactSheet extends StatefulWidget {
  const _ContactSheet(this.contacts);
  final List<PhoneContact> contacts;

  @override
  State<_ContactSheet> createState() => _ContactSheetState();
}

class _ContactSheetState extends State<_ContactSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final digits = _q.replaceAll(RegExp(r'\D'), '');
    final list = [
      for (final c in widget.contacts)
        if (q.isEmpty || c.name.toLowerCase().contains(q) || (digits.length > 2 && (c.mobile ?? '').contains(digits))) c
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(kPad, 0, kPad, 4),
        child: T('Choose from contacts', size: 20, w: 800, ls: -0.01),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(kPad, 0, kPad, 12),
        child: T('We fill in their name, number and birthday. Nothing else leaves your phone.', size: 13, lh: 1.4, color: kSub),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(kPad, 0, kPad, 12),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kChipLine)),
          child: Row(children: [
            const Icon(Icons.search_rounded, size: 20, color: kMuted),
            const SizedBox(width: 10),
            Expanded(
              child: Material(
                type: MaterialType.transparency,
                child: TextField(
                  scrollPadding: kFieldScrollPadding,
                  autofocus: false,
                  onChanged: (v) => setState(() => _q = v.trim()),
                  cursorColor: kSapphire,
                  style: ts(size: 16, w: 600),
                  decoration: InputDecoration.collapsed(hintText: 'Search name or number', hintStyle: ts(size: 16, color: kMuted)),
                ),
              ),
            ),
          ]),
        ),
      ),
      Expanded(
        child: list.isEmpty
            ? const Center(child: T('No contacts match', size: 15, color: kSub))
            : ListView.separated(
                padding: EdgeInsets.fromLTRB(kPad, 0, kPad, MediaQuery.viewInsetsOf(context).bottom + 24),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final c = list[i];
                  return Tap(
                    scale: 0.98,
                    onTap: () => Navigator.pop(context, c),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: softShadow),
                      child: Row(children: [
                        personAvatar(c.name, size: 40, fontSize: 14),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            T(c.name, size: 15, w: 700, ellipsis: true),
                            if (c.mobile != null) T(c.mobile!, size: 13, color: kSub, ellipsis: true),
                          ]),
                        ),
                        const Icon(Icons.add_circle_outline_rounded, size: 22, color: kSapphire),
                      ]),
                    ),
                  );
                },
              ),
      ),
    ]);
  }
}
