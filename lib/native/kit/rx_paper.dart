import 'package:flutter/material.dart';

import 'kit.dart';

/// The handwritten prescription page the design shows (232 x 310), drawn
/// natively. Scale it with [RxPaper.thumb] for small previews.
class RxPaper extends StatelessWidget {
  const RxPaper({super.key, this.doctor = 'Dr. Meera Rao', this.patient = 'Rajesh Sharma', this.date = '18/11/26'});
  final String doctor;
  final String patient;
  final String date;

  /// A preview of [w] x [h], cropped from the top of the page.
  static Widget thumb({double w = 52, double h = 64, double radius = 10}) => Container(
        width: w,
        height: h,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), boxShadow: [sh(0, 2, 8, kInk14)]),
        child: FittedBox(fit: BoxFit.fitWidth, alignment: Alignment.topCenter, child: const RxPaper()),
      );

  @override
  Widget build(BuildContext context) {
    const hand = Color(0xFF1F3A7A);
    TextStyle script(double s, {Color c = hand}) =>
        TextStyle(fontFamily: 'Caveat', fontSize: s, color: c, height: 1.35, fontWeight: FontWeight.w400);
    Widget line(String a, String b) => Row(children: [
          Expanded(child: Text(a, maxLines: 1, overflow: TextOverflow.clip, softWrap: false, style: script(16))),
          Text(b, style: script(16)),
        ]);
    return TextCap(
        child: Container(
      width: 232,
      height: 310,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(color: kPaperWarm, borderRadius: BorderRadius.circular(6)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.only(bottom: 7),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kAzure, width: 1.5))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(doctor, size: 11, w: 800, color: kSapphire),
                const T('MBBS, MD (General Medicine)\nReg. No. KMC 48213', size: 7, color: kSub),
              ]),
            ),
            const T('Sunrise Clinic\nIndiranagar, Bengaluru', size: 7, color: kSub, align: TextAlign.right),
          ]),
        ),
        const SizedBox(height: 7),
        Row(children: [
          const T('Patient: ', size: 7.5, color: kSub),
          Text(patient, style: script(13)),
          const Spacer(),
          const T('Date: ', size: 7.5, color: kSub),
          Text(date, style: script(13)),
        ]),
        const SizedBox(height: 6),
        const Text('℞',
            style: TextStyle(
                fontFamily: 'Georgia',
                fontFamilyFallback: ['Times New Roman', 'serif'],
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: kSapphire)),
        const SizedBox(height: 2),
        line('1. Tab Telmisartan 40mg', '1-0-0 × 30d'),
        line('2. Tab Metformin 500mg', '1-0-1 × 30d'),
        line('3. Tab Atorvastatin 10mg', '0-0-1 × 30d'),
        const SizedBox(height: 6),
        Text('Review after 1 month. Low salt diet.', style: script(14, c: const Color(0xFF3B5591))),
        const Sv('k519a68', w: 96, h: 32),
        const Spacer(),
        const T('Signature', size: 7, color: kSub, align: TextAlign.right),
      ]),
    ));
  }
}

/// The lab-report bars thumbnail.
Widget reportThumb() => Container(
      width: 52,
      height: 64,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: kGreenWash,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kGreenLine),
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (h, c) in const [(14.0, 0xFF9FC3B2), (22.0, 0xFF9FC3B2), (30.0, 0xFFE0A36B), (18.0, 0xFF9FC3B2), (26.0, 0xFFE0A36B)])
            Container(
              width: 6,
              height: h,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(color: Color(c), borderRadius: BorderRadius.circular(2)),
            ),
        ]),
        const SizedBox(height: 6),
        Container(width: 30, height: 3, decoration: BoxDecoration(color: const Color(0xFFCFE3D8), borderRadius: BorderRadius.circular(2))),
      ]),
    );

/// A plain page for a prescription on the live server, where the sample's
/// drawn page (with its made-up doctor and patient) must not show: the Rx
/// mark and a few lines, no names.
Widget plainRxThumb() => Container(
      width: 52,
      height: 64,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), boxShadow: [sh(0, 2, 8, kInk14)]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Rx', style: ts(size: 13, w: 800, color: kSapphire)),
        for (final w in const [32.0, 26.0, 34.0, 20.0])
          Container(width: w, height: 3, margin: const EdgeInsets.only(top: 5), decoration: BoxDecoration(color: kMist, borderRadius: BorderRadius.circular(2))),
      ]),
    );
