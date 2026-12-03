import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/device/sounds.dart';
import '../data/doses.dart';
import '../data/family.dart';
import '../kit/actions.dart';
import '../kit/kit.dart';
import '../nav.dart';

/// Home's "Today" card: each person's next dose with a Taken button right
/// there, and how much of the day is done.
class TodayCard extends ConsumerStatefulWidget {
  const TodayCard({super.key});

  @override
  ConsumerState<TodayCard> createState() => _TodayCardState();
}

class _TodayCardState extends ConsumerState<TodayCard> {
  final _busy = <int>{};

  Future<void> _taken(Dose d) async {
    if (!_busy.add(d.id)) return;
    setState(() {});
    HapticFeedback.mediumImpact();
    Sounds.success();
    try {
      await ref.read(dosesProvider.notifier).act(d, 'taken');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      _busy.remove(d.id);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final doses = ref.watch(dosesProvider).valueOrNull;
    if (doses == null || doses.isEmpty) return const SizedBox.shrink();
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    final ids = <int>[for (final d in doses) d.memberId].toSet().toList();
    // Family order: you first, then as the family list has them.
    ids.sort((a, b) {
      int rank(int id) {
        final i = family.indexWhere((m) => m.id == id);
        return i < 0 ? 99 : (family[i].isSelf ? -1 : i);
      }

      return rank(a).compareTo(rank(b));
    });
    final taken = doses.where((d) => d.status == 'taken').length;
    final total = doses.length;
    Member? member(int id) => family.where((m) => m.id == id).firstOrNull;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(child: Label('TODAY', size: 11, ls: 0.12, color: kSub, padding: EdgeInsets.zero)),
          T('$taken of $total taken', size: 13, w: 700, color: kSub),
          const SizedBox(width: 8),
          SizedBox(
            width: 22,
            height: 22,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: total == 0 ? 0 : taken / total),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => CircularProgressIndicator(value: v, strokeWidth: 3.2, color: kGreen, backgroundColor: kLine),
            ),
          ),
        ]),
        const SizedBox(height: 6),
        for (final (i, id) in ids.indexed) ...[
          if (i > 0) const Divider(height: 1, thickness: 1, indent: 52, color: kLine),
          _row(member(id), doses.where((d) => d.memberId == id).toList()),
        ],
        Tap(
          scale: 0.98,
          onTap: () => go(context, 'DoseTracker'),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              T('All of today’s doses', size: 14, w: 700, color: kSapphire),
              SizedBox(width: 4),
              Icon(CupertinoIcons.chevron_right, size: 13, color: kSapphire),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _row(Member? m, List<Dose> mine) {
    final next = mine.where((d) => !d.done).firstOrNull;
    final left = mine.where((d) => !d.done).length;
    final name = m == null ? 'Someone' : (m.isSelf ? 'You' : m.short);
    final late = next != null && next.at.isBefore(DateTime.now().subtract(const Duration(minutes: 30)));
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      child: Padding(
        key: ValueKey(next?.id ?? 'done-${m?.id}'),
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          Initials(name == 'You' ? 'Y' : name[0], size: 40, bg: next == null ? kGreenTint : kSky, fg: next == null ? kGreen : kSapphire),
          const SizedBox(width: 12),
          Expanded(
            child: next == null
                ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T(name, size: 15, w: 800),
                    T('All ${mine.length} done for today', size: 13, color: kGreen, w: 600),
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(child: T(name, size: 15, w: 800, ellipsis: true)),
                      const SizedBox(width: 6),
                      T('· ${next.time}', size: 13, w: 700, color: late ? kRed : kSub),
                    ]),
                    T('${next.name}${left > 1 ? '  +${left - 1} more' : ''}', size: 13, color: kInk2, ellipsis: true),
                  ]),
          ),
          const SizedBox(width: 10),
          if (next == null)
            const Icon(CupertinoIcons.checkmark_circle_fill, size: 26, color: kGreen)
          else
            Tap(
              scale: 0.92,
              label: 'Mark ${next.name} taken for $name',
              onTap: _busy.contains(next.id) ? null : () => _taken(next),
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(color: kSapphire, borderRadius: BorderRadius.circular(999)),
                child: Center(
                  child: _busy.contains(next.id)
                      ? const CupertinoActivityIndicator(color: Colors.white, radius: 8)
                      : const Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(CupertinoIcons.checkmark, size: 14, color: Colors.white),
                          SizedBox(width: 5),
                          T('Taken', size: 13.5, w: 800, color: Colors.white),
                        ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
