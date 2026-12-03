import 'package:flutter/material.dart';

import '../../core/device/contacts.dart';
import 'kit.dart';
import 'scenes.dart';

/// A searchable sheet of the phone's contacts. Returns the one tapped.
Future<PhoneContact?> pickContact(BuildContext context, List<PhoneContact> contacts) {
  return showAppSheet<PhoneContact>(
    context,
    full: true,
    title: 'Choose from contacts',
    subtitle: 'We fill in their name, number and birthday. Nothing else leaves your phone.',
    builder: (_, sc) => _ContactSheet(contacts, sc),
  );
}

class _ContactSheet extends StatefulWidget {
  const _ContactSheet(this.contacts, this.scroll);
  final List<PhoneContact> contacts;
  final ScrollController scroll;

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
    // The search floats in glass over the list; contacts fade out as they
    // slide up under it.
    const searchH = 48.0, fade = 28.0, top = searchH + 12;
    final search = LiquidGlass(
      height: searchH,
      padding: const EdgeInsets.symmetric(horizontal: 16),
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
              decoration: InputDecoration.collapsed(hintText: tr('Search name or number'), hintStyle: ts(size: 16, color: kMuted)),
            ),
          ),
        ),
      ]),
    );
    return Stack(children: [
      Positioned.fill(
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, (top - 10) / r.height, (top + fade) / r.height, 1],
            colors: const [Colors.transparent, Colors.transparent, Colors.black, Colors.black],
          ).createShader(r),
          child: list.isEmpty
              ? const SingleChildScrollView(
                  padding: EdgeInsets.only(top: top),
                  child: SwaraEmpty('No contacts match', body: 'Try a first name or the last few digits.'),
                )
              : ListView.separated(
                  controller: widget.scroll,
                  padding: EdgeInsets.fromLTRB(kPad, top + 4, kPad, MediaQuery.viewInsetsOf(context).bottom + 24),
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
      ),
      Positioned(left: kPad, right: kPad, top: 0, child: search),
    ]);
  }
}
