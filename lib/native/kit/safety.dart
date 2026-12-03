import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../data/interactions.dart';
import 'kit.dart';

/// "Pharmacist verified": shown on prescriptions and orders a licensed
/// pharmacist has checked.
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, this.dark = false, this.label = 'Pharmacist verified'});
  final bool dark;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
        label: trn(label),
        excludeSemantics: true,
        child: Container(
          height: 24,
          padding: const EdgeInsets.fromLTRB(6, 0, 9, 0),
          decoration: BoxDecoration(
            color: dark ? const Color(0x2633C48D) : kGreenTint,
            borderRadius: BorderRadius.circular(999),
            border: dark ? Border.all(color: const Color(0x5533C48D)) : null,
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(CupertinoIcons.checkmark_seal_fill, size: 14, color: dark ? const Color(0xFF7FE0B4) : kGreen),
            const SizedBox(width: 4),
            T(label, size: 11.5, w: 800, color: dark ? const Color(0xFFBFF0D8) : kGreen),
          ]),
        ),
      );
}

/// The medicine check: clashes found among someone's medicines, with what to
/// do. Says plainly that it doesn't replace a pharmacist or doctor.
class InteractionCard extends StatelessWidget {
  const InteractionCard(this.found, {super.key, this.who});
  final List<Interaction> found;

  /// "Maa’s medicines", for the heading.
  final String? who;

  @override
  Widget build(BuildContext context) {
    final ask = found.any((i) => i.severity == Severity.ask);
    final fg = ask ? kRed : kAmber;
    final bg = ask ? kRedTint : kAmberTint;
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: fg.withAlpha(70)),
          boxShadow: softShadow,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(11)),
              child: Icon(ask ? CupertinoIcons.exclamationmark_shield_fill : CupertinoIcons.clock_fill, size: 18, color: fg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T('Medicine check', size: 11, w: 800, ls: 0.1, color: fg),
                T(found.length == 1 ? '1 thing to know${who == null ? '' : ' about $who'}' : '${found.length} things to know${who == null ? '' : ' about $who'}',
                    size: 16, w: 800, lh: 1.25),
              ]),
            ),
          ]),
          for (final i in found) ...[
            const SizedBox(height: 12),
            Container(height: 1, color: kLine),
            const SizedBox(height: 12),
            T(i.pair, size: 15, w: 800),
            const SizedBox(height: 3),
            T(i.why, size: 13.5, lh: 1.45, color: kBody),
            const SizedBox(height: 6),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.only(top: 2), child: Icon(CupertinoIcons.arrow_right_circle_fill, size: 15, color: fg)),
              const SizedBox(width: 6),
              Expanded(
                child: T(
                    i.gapNow != null && i.severity == Severity.space
                        ? '${i.advice} Today they’re ${_hours(i.gapNow!)} apart.'
                        : i.advice,
                    size: 13.5,
                    w: 700,
                    lh: 1.45,
                    color: kInk),
              ),
            ]),
          ],
          const SizedBox(height: 12),
          const T('A pharmacist’s check is the final word. Never stop a medicine without asking your doctor.',
              size: 12, lh: 1.4, color: kSub),
        ]),
      ),
    );
  }

  static String _hours(double h) {
    if (h < 1) return '${(h * 60).round()} minutes';
    final r = (h * 2).round() / 2;
    return '${r == r.roundToDouble() ? r.toInt() : r} ${r == 1 ? 'hour' : 'hours'}';
  }
}
