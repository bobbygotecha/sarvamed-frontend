import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../data/cabinet.dart';
import '../data/family.dart';
import '../kit/fields.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';

const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Jan 2027", as strips print it.
String expiryLabel(DateTime d) => '${_mon[d.month - 1]} ${d.year}';

/// "Expired", "Expires next month", "Expires Jan 2027".
String expiryText(CabinetItem i) {
  if (i.expired) return 'Expired ${expiryLabel(i.expiry)}';
  final n = clock();
  final months = (i.expiry.year - n.year) * 12 + i.expiry.month - n.month;
  if (months <= 0) return 'Expires this month';
  if (months == 1) return 'Expires next month';
  return 'Expires ${expiryLabel(i.expiry)}';
}

/// Medicines at home and when they expire.
class CabinetScreen extends ConsumerWidget {
  const CabinetScreen({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final family = ref.read(familyProvider).valueOrNull ?? const <Member>[];
    final people = family.isEmpty ? const ['You'] : [for (final m in family) m.short];
    final name = TextEditingController();
    var who = people.first;
    DateTime? expiry;
    String? problem;
    final ok = await showFormSheet<bool>(
      context,
      title: 'Add a medicine',
      action: 'Add to cabinet',
      body: (c, set) => VStack(gap: 16, [
        NField(label: 'Medicine', controller: name, hint: 'Shelcal 500', autofocus: true),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.only(left: 2, bottom: 8), child: Label('FOR', size: 11, ls: 0.12, color: kSub)),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in people) Choice(p, selected: who == p, onTap: () => set(() => who = p)),
          ]),
        ]),
        Tap(
          scale: 0.98,
          onTap: () async {
            final d = await pickDate(c, title: 'Expiry date', initial: expiry ?? DateTime(clock().year + 1, clock().month, 1), max: DateTime(2040));
            if (d != null) set(() => expiry = DateTime(d.year, d.month + 1, 0));
          },
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: kField, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Icon(CupertinoIcons.calendar, size: 20, color: kSub),
              const SizedBox(width: 10),
              Expanded(
                child: T(expiry == null ? 'Expiry date (on the strip)' : 'Expires ${expiryLabel(expiry!)}',
                    size: 15, w: expiry == null ? 400 : 700, color: expiry == null ? kMuted : kInk),
              ),
              const Icon(CupertinoIcons.chevron_right, size: 15, color: kMuted),
            ]),
          ),
        ),
        if (problem != null) T(problem!, size: 13, w: 600, color: kRed),
      ]),
      onDone: () {
        problem = name.text.trim().isEmpty ? 'Add the medicine’s name.' : (expiry == null ? 'Pick the expiry date.' : null);
        if (problem != null) {
          HapticFeedback.heavyImpact();
          return null;
        }
        return true;
      },
    );
    if (ok == true) {
      try {
        await ref.read(cabinetProvider.notifier).add(name.text.trim(), who, expiry!);
        if (context.mounted) toast(context, 'Added. We’ll remind you before it expires.');
      } catch (e) {
        if (context.mounted) toast(context, friendlyError(e));
      }
    }
  }

  Future<void> _open(BuildContext context, WidgetRef ref, CabinetItem i) async {
    final v = await showAppSheet<String>(
      context,
      title: i.name,
      subtitle: 'For ${i.who}${i.from == null ? '' : ' · ${i.from}'}',
      builder: (c, sc) => SheetList(controller: sc, padding: sheetPad(c), children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: i.expired ? kRedTint : (i.soon ? kAmberTint : Colors.white),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(i.expired ? CupertinoIcons.exclamationmark_octagon_fill : CupertinoIcons.calendar,
                size: 22, color: i.expired ? kRed : (i.soon ? kAmber : kSapphire)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(expiryText(i), size: 16, w: 800),
                const SizedBox(height: 4),
                T(
                    i.expired
                        ? 'Don’t take it. Hand it to a pharmacy for safe disposal rather than throwing it in the bin or flushing it.'
                        : i.soon
                            ? 'Use it up first, or reorder in time if it’s a regular medicine.'
                            : 'We’ll remind you a month before it expires.',
                    size: 13.5,
                    lh: 1.45,
                    color: kBody),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: softShadow),
          child: Column(children: [
            NRow(title: 'Change expiry date', icon: 'k5e70c7', onTap: () => Navigator.pop(c, 'date')),
            NRow(title: i.expired ? 'Mark as thrown away' : 'Used up · remove', icon: 'k1fe728', onTap: () => Navigator.pop(c, 'remove')),
          ]),
        ),
      ]),
    );
    if (!context.mounted) return;
    if (v == 'date') {
      final d = await pickDate(context, title: 'Expiry date', initial: i.expiry, max: DateTime(2040));
      if (d != null) {
        try {
          await ref.read(cabinetProvider.notifier).setExpiry(i, DateTime(d.year, d.month + 1, 0));
        } catch (e) {
          if (context.mounted) toast(context, friendlyError(e));
        }
      }
    } else if (v == 'remove') {
      try {
        await ref.read(cabinetProvider.notifier).remove(i);
      } catch (e) {
        if (context.mounted) toast(context, friendlyError(e));
      }
      if (context.mounted) toast(context, '${i.name} removed');
    }
  }

  Widget _row(BuildContext context, WidgetRef ref, CabinetItem i) {
    final (fg, bg) = i.expired ? (kRed, kRedTint) : (i.soon ? (kAmber, kAmberTint) : (kSub, kBg));
    // Swipe left: used up, or thrown away once expired.
    return Swipe(
      id: 'cabinet-${i.id}',
      label: i.expired ? 'Thrown away' : 'Used up',
      icon: i.expired ? CupertinoIcons.delete : CupertinoIcons.checkmark_alt,
      color: i.expired ? kRed : kGreen,
      onSwipe: () async {
        try {
          await ref.read(cabinetProvider.notifier).remove(i);
        } catch (e) {
          if (context.mounted) toast(context, friendlyError(e));
        }
      },
      child: _card(context, ref, i, fg, bg),
    );
  }

  Widget _card(BuildContext context, WidgetRef ref, CabinetItem i, Color fg, Color bg) {
    return Tap(
      scale: 0.99,
      onTap: () => _open(context, ref, i),
      child: Card2(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: i.expired ? kRedTint : kBlueTint, borderRadius: BorderRadius.circular(14)),
            child: Center(child: Sv('k24a4fc', size: 20, color: i.expired ? kRed : kSapphire)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(i.name, size: 15.5, w: 800, ellipsis: true),
              const SizedBox(height: 2),
              T('For ${i.who}', size: 13, color: kSub),
            ]),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
            child: T(i.expired ? 'Expired' : expiryLabel(i.expiry),
                size: 12, w: 800, color: fg),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(cabinetProvider);
    final expired = items.where((i) => i.expired).toList();
    final soon = items.where((i) => i.soon).toList();
    final fine = items.where((i) => !i.expired && !i.soon).toList();
    List<Widget> group(String label, List<CabinetItem> l) => [
          if (l.isNotEmpty) box(Label('$label · ${l.length}'), t: 22),
          for (final i in l) box(_row(context, ref, i), t: 10),
        ];
    return NScreen(
      headerHeight: 84,
      header: TopBar(title: 'Medicine cabinet', titleSize: 19, sub: '${items.length} ${items.length == 1 ? 'medicine' : 'medicines'} at home'),
      onRefresh: () => ref.read(cabinetProvider.notifier).refresh(),
      bottom: BottomBar(
        child: PrimaryButton('Add a medicine', icon: const Icon(CupertinoIcons.add, size: 19, color: Colors.white), onTap: () => _add(context, ref)),
      ),
      slivers: [
        if (items.isEmpty)
          box(const SwaraEmpty('Nothing in the cabinet', body: 'Add the medicines you keep at home and we’ll remind you before they expire.',
              frames: SwaraEmpty.relaxed))
        else
          box(
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(16)),
              child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(CupertinoIcons.bell_fill, size: 17, color: kSapphire),
                SizedBox(width: 10),
                Expanded(
                  child: T('We remind you a month before anything expires, and again on the day.', size: 13.5, lh: 1.45, color: kSapphire),
                ),
              ]),
            ),
            t: 4,
          ),
        ...group('EXPIRED', expired),
        ...group('EXPIRING SOON', soon),
        ...group('GOOD', fine),
        box(const SizedBox(height: 24)),
      ],
    );
  }
}
