import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/lab_results.dart';
import '../data/session.dart';
import '../kit/kit.dart';
import '../nav.dart';

/// Home: the family's latest flags from their lab reports, each opening that
/// person's analysis. Hidden while loading, on error, and when there's
/// nothing to look at.
class HomeInsightsCard extends ConsumerWidget {
  const HomeInsightsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flags = ref.watch(homeFlagsProvider).valueOrNull ?? const <HomeFlag>[];
    if (flags.isEmpty) return const SizedBox.shrink();
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.fromLTRB(18, 18, 14, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(begin: Alignment(-0.5, -1), end: Alignment(0.5, 1), colors: [kSapphire, kNavy]),
        boxShadow: [sh(0, 14, 30, kInk22)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        HStack(gap: 6, const [
          Sv('k57ca2c', size: 13),
          Flexible(child: Label('INSIGHTS', size: 11, ls: 0.16, color: kTeal)),
        ]),
        const SizedBox(height: 6),
        const T('Worth a look in recent reports', size: 18, w: 700, lh: 1.25, ls: -0.01, color: Colors.white),
        const SizedBox(height: 6),
        for (final f in flags.take(3))
          Tap(
            scale: 0.98,
            label: '${f.who}: ${f.title}',
            onTap: () {
              analysisMemberId = f.memberId;
              go(context, 'Analysis');
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: f.rank == 0 ? kOrange : kTeal),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: T('${f.who} · ${f.title}', size: 14, w: 600, lh: 1.35, color: Colors.white, maxLines: 3, ellipsis: true),
                  ),
                ),
                const Icon(CupertinoIcons.chevron_right, size: 14, color: kOnDark),
              ]),
            ),
          ),
        const SizedBox(height: 2),
        const T('Not a diagnosis. Talk to a doctor about anything that worries you.', size: 12, lh: 1.4, color: kOnDark),
        const SizedBox(height: 8),
      ]),
    );
  }
}
