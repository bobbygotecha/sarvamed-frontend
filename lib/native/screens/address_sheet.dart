import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../data/addresses.dart';
import '../data/order.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';

/// "Deliver to": the saved addresses, tap one to deliver there. Opens from
/// the address at the top of Home.
Future<void> showAddressSheet(BuildContext context) => showAppSheet<void>(
      context,
      title: 'Deliver to',
      subtitle: 'Medicines and lab collections go to this address.',
      builder: (c, sc) => _AddressSheet(sc),
    );

class _AddressSheet extends ConsumerStatefulWidget {
  const _AddressSheet(this.scroll);
  final ScrollController scroll;

  @override
  ConsumerState<_AddressSheet> createState() => _AddressSheetState();
}

class _AddressSheetState extends ConsumerState<_AddressSheet> {
  int? _busy;

  Future<void> _choose(Address a) async {
    if (a.isDefault) {
      Navigator.of(context).pop();
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _busy = a.id);
    try {
      await makeDefaultAddress(ref, a);
      if (!mounted) return;
      await warnIfNotServed(context, ref, a.pincode);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _busy = null);
        toast(context, friendlyError(e));
      }
    }
  }

  void _manage() {
    final nav = Navigator.of(context);
    nav.pop();
    go(nav.context, 'Addresses');
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(addressesProvider);
    final items = list.valueOrNull ?? const <Address>[];
    return SheetList(
      controller: widget.scroll,
      padding: sheetPad(context),
      children: [
        if (list.isLoading && items.isEmpty)
          const Padding(padding: EdgeInsets.all(40), child: Center(child: CupertinoActivityIndicator()))
        else if (items.isEmpty)
          const SwaraEmpty('No saved addresses yet', body: 'Add one below to get medicines delivered.', frames: SwaraEmpty.relaxed)
        else
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
            child: Column(children: [
              for (final (i, a) in items.indexed) ...[
                if (i > 0) const Divider(height: 1, thickness: 1, indent: 72, color: kLine),
                Tap(
                  scale: 0.99,
                  haptic: false,
                  label: '${a.title}, ${a.line}',
                  onTap: _busy == null ? () => _choose(a) : null,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Row(children: [
                      IconTile(a.icon, tone: a.isDefault ? Tone.blue : Tone.neutral),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          T(a.title, size: 16, w: 800),
                          const SizedBox(height: 2),
                          T([a.line, a.area, a.cityLine].where((e) => e.isNotEmpty).join(', '),
                              size: 13, lh: 1.4, color: kSub, maxLines: 2, ellipsis: true),
                        ]),
                      ),
                      const SizedBox(width: 10),
                      _busy == a.id
                          ? const CupertinoActivityIndicator()
                          : Icon(a.isDefault ? CupertinoIcons.check_mark_circled_solid : CupertinoIcons.circle,
                              size: 24, color: a.isDefault ? kSapphire : kBorderStrong),
                    ]),
                  ),
                ),
              ],
            ]),
          ),
        const SizedBox(height: 14),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
          child: Tap(
            scale: 0.99,
            onTap: _manage,
            child: const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(children: [
                SizedBox(
                  width: 40,
                  height: 40,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.all(Radius.circular(12))),
                    child: Icon(CupertinoIcons.plus, size: 20, color: kSapphire),
                  ),
                ),
                SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T('Add or manage addresses', size: 16, w: 800),
                    SizedBox(height: 2),
                    T('Use your current location or type one in', size: 13, color: kSub),
                  ]),
                ),
                Icon(CupertinoIcons.chevron_right, size: 16, color: kMuted),
              ]),
            ),
          ),
        ),
      ],
    );
  }
}
