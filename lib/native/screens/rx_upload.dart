import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/device/scanner.dart';
import '../../core/device/media.dart';
import '../../core/providers.dart';
import '../data/family.dart';
import '../data/order.dart' show openRecordPages;
import '../data/records.dart';
import '../data/rx_draft.dart';
import '../kit/kit.dart';
import '../nav.dart';

class RxUploadScreen extends ConsumerWidget {
  const RxUploadScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The family's own prescriptions, newest first (none: no section).
    final saved = [
      for (final r in ref.watch(recordsProvider).valueOrNull ?? const <HealthRecord>[])
        if (r.kind == RecordKind.prescription) r
    ].take(3).toList();
    final people = {for (final m in ref.watch(familyProvider).valueOrNull ?? const <Member>[]) m.id: m};
    Widget check(String t) => Row(children: [
          Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: kGreenTint),
            child: const Center(child: Sv('k4bdee8', size: 13, color: kGreen)),
          ),
          const SizedBox(width: 10),
          Expanded(child: T(t, size: 14, color: kInk2)),
        ]);
    return NScreen(
      headerHeight: 84,
      header: const TopBar(title: 'Upload prescription', titleSize: 19),
      slivers: [
        box(
          VStack(gap: 22, [
            FadeIn(
              child: Layered(
                padding: const EdgeInsets.fromLTRB(20, 18, 6, 18),
                base: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(begin: Alignment(-0.4, -1), end: Alignment(0.4, 1), colors: [kNavyMid, kNavy]),
                ),
                overlay: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const RadialGradient(center: Alignment(0.7, 0), radius: 0.9, colors: [kGlow, kGlow00]),
                ),
                child: Row(children: [
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('3 SIMPLE STEPS', size: 11, w: 700, ls: 0.18, color: kTeal),
                      SizedBox(height: 6),
                      T('Upload, we verify, you get medicines', size: 21, w: 600, lh: 1.2, ls: -0.015, color: Colors.white),
                      SizedBox(height: 10),
                      Row(children: [
                        Sv('ke276db', size: 15, color: kOnDark),
                        SizedBox(width: 6),
                        Flexible(child: T('Verified in about 10 minutes', size: 13, color: kOnDark)),
                      ]),
                    ]),
                  ),
                  Bob(dy: 8, ms: 5000, rotate: 0, child: img('0f1636888968f5598bd34f1d4a8e7a8d.webp', w: 128, h: 128)),
                ]),
              ),
            ),
            FadeIn(
              delay: const Duration(milliseconds: 60),
              child: VStack(gap: 12, [
                const T('How would you like to upload?', size: 17, w: 800),
                Tap(
                  scale: 0.98,
                  onTap: () => _pick(context, ref, PageSource.camera),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(
                        begin: Alignment(-0.6, -1),
                        end: Alignment(0.6, 1),
                        colors: [kAzure, kSapphire, kNavy],
                        stops: [0, 0.6, 1],
                      ),
                      boxShadow: buttonShadow,
                    ),
                    child: HStack(gap: 14, [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: kWhite14,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: kWhite20),
                        ),
                        child: const Center(child: Sv('k54929a', size: 24, color: Colors.white)),
                      ),
                      const Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          T('Take a photo', size: 16, w: 800, color: Colors.white),
                          SizedBox(height: 2),
                          T('Best for paper prescriptions', size: 13, color: kOnDark),
                        ]),
                      ),
                      const Sv('k2f45b7', size: 20, color: Colors.white),
                    ]),
                  ),
                ),
                HStack(gap: 12, [
                  _option(context, ref, PageSource.gallery, 'kbc8ea8', 'Gallery', 'Pick a saved photo'),
                  _option(context, ref, PageSource.pdf, 'k84b50d', 'PDF', 'From files or email'),
                ]),
              ]),
            ),
            if (saved.isNotEmpty)
              FadeIn(
                delay: const Duration(milliseconds: 120),
                child: VStack(gap: 12, [
                  const T('Your saved prescriptions', size: 17, w: 800),
                  NGroup(inset: 0, [for (final r in saved) _saved(context, ref, r, people)]),
                ]),
              ),
            FadeIn(
              delay: const Duration(milliseconds: 180),
              child: Card2(
                padding: const EdgeInsets.all(18),
                child: VStack(gap: 10, [
                  const Padding(padding: EdgeInsets.only(bottom: 2), child: T('A valid prescription shows', size: 16, w: 800)),
                  check('Doctor’s name and signature'),
                  check('Patient’s name and date'),
                  check('Medicine names and dosage'),
                  check('Issued within the last 6 months'),
                ]),
              ),
            ),
            const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Sv('k0ca4e9', size: 15, color: kSub),
              SizedBox(width: 8),
              T('Only our licensed pharmacists can see it', size: 13, color: kSub),
            ]),
          ]),
          t: 4,
        ),
      ],
    );
  }

  /// Opens our own camera, or photos or Files; on success goes to review.
  Future<void> _pick(BuildContext context, WidgetRef ref, PageSource source) async {
    ref.read(rxDraftProvider.notifier).clear();
    if (source == PageSource.camera) {
      // iOS: Apple's document scanner; elsewhere, or if it can't open, our camera.
      final scanned = await scanDocuments(max: RxDraft.maxPages);
      if (!context.mounted) return;
      if (scanned == null) {
        go(context, 'RxCamera');
      } else if (scanned.isNotEmpty) {
        ref.read(rxDraftProvider.notifier).add(scanned);
        go(context, 'RxReview');
      }
      return;
    }
    if (await addPages(context, ref, source) && context.mounted) go(context, 'RxReview');
  }

  Widget _option(BuildContext context, WidgetRef ref, PageSource source, String icon, String title, String sub) => Expanded(
        child: Tap(
          scale: 0.96,
          onTap: () => _pick(context, ref, source),
          child: Card2(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              IconTile(icon, size: 44, iconSize: 22, radius: 14),
              const SizedBox(height: 12),
              T(title, size: 15, w: 800),
              const SizedBox(height: 2),
              T(sub, size: 13, color: kSub),
            ]),
          ),
        ),
      );

  Widget _saved(BuildContext context, WidgetRef ref, HealthRecord r, Map<int, Member> people) {
    final who = people[r.memberId];
    return NRow(
      leading: const IconTile('kf6efbc', tone: Tone.neutral, fg: kSapphire),
      title: r.title,
      sub: [if (who != null) 'For ${who.short}', DateFormat('dd MMM yyyy').format(r.date)].join(' · '),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      trailing: const T('View', size: 14, w: 700, color: kSapphire),
      onTap: () {
        if (r.orderId == null && ref.read(sampleModeProvider)) {
          go(context, 'RxViewer'); // the sample's own viewer
        } else {
          openRecordPages(context, ref, r.id, orderId: r.orderId);
        }
      },
    );
  }
}
