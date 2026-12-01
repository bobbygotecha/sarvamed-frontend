import 'package:flutter/material.dart';

import '../kit/kit.dart';
import '../nav.dart';

class RxUploadScreen extends StatelessWidget {
  const RxUploadScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget check(String t) => Row(children: [
          Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFE3F1EA)),
            child: const Center(child: Sv('k4bdee8', size: 13, color: Color(0xFF1E6B45))),
          ),
          const SizedBox(width: 10),
          Expanded(child: T(t, size: 14, color: const Color(0xFF2A3A52))),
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
                  gradient: const LinearGradient(begin: Alignment(-0.4, -1), end: Alignment(0.4, 1), colors: [Color(0xFF142E52), Color(0xFF10243E)]),
                ),
                overlay: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const RadialGradient(center: Alignment(0.7, 0), radius: 0.9, colors: [Color(0xFF2A5590), Color(0x002A5590)]),
                ),
                child: Row(children: [
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('3 SIMPLE STEPS', size: 11, w: 700, ls: 0.18, color: Color(0xFFB4CCCB)),
                      SizedBox(height: 6),
                      T('Upload, we verify, you get medicines', size: 21, w: 600, lh: 1.2, ls: -0.015, color: Colors.white),
                      SizedBox(height: 10),
                      Row(children: [
                        Sv('ke276db', size: 15, color: Color(0xFFC9D6EA)),
                        SizedBox(width: 6),
                        T('Verified in about 10 minutes', size: 13, color: Color(0xFFC9D6EA)),
                      ]),
                    ]),
                  ),
                  Bob(dy: 8, ms: 5000, rotate: 0, child: img('0f1636888968f5598bd34f1d4a8e7a8d.png', w: 128, h: 128)),
                ]),
              ),
            ),
            FadeIn(
              delay: const Duration(milliseconds: 60),
              child: VStack(gap: 12, [
                const T('How would you like to upload?', size: 17, w: 800),
                Tap(
                  scale: 0.98,
                  onTap: () => go(context, 'RxCamera'),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(
                        begin: Alignment(-0.6, -1),
                        end: Alignment(0.6, 1),
                        colors: [Color(0xFF2C5A97), Color(0xFF193A65), Color(0xFF10243E)],
                        stops: [0, 0.6, 1],
                      ),
                      boxShadow: [sh(0, 14, 28, const Color(0x47193A65))],
                    ),
                    child: HStack(gap: 14, [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: const Color(0x24FFFFFF),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0x33FFFFFF)),
                        ),
                        child: const Center(child: Sv('k54929a', size: 24, color: Colors.white)),
                      ),
                      const Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          T('Take a photo', size: 16, w: 800, color: Colors.white),
                          SizedBox(height: 2),
                          T('Best for paper prescriptions', size: 13, color: Color(0xFFC9D6EA)),
                        ]),
                      ),
                      const Sv('k2f45b7', size: 20, color: Colors.white),
                    ]),
                  ),
                ),
                HStack(gap: 12, [
                  _option(context, 'kbc8ea8', 'Gallery', 'Pick a saved photo'),
                  _option(context, 'k84b50d', 'PDF', 'From files or email'),
                ]),
              ]),
            ),
            FadeIn(
              delay: const Duration(milliseconds: 120),
              child: VStack(gap: 12, [
                const T('Or use a saved prescription', size: 17, w: 800),
                NGroup(inset: 0, [
                  _saved(context, 'Dr. Meera Rao', 'For Papa · 18 Nov 2026 · 3 medicines'),
                  _saved(context, 'Dr. Arjun Menon', 'For You · 02 Oct 2026 · 2 medicines'),
                ]),
              ]),
            ),
            FadeIn(
              delay: const Duration(milliseconds: 180),
              child: Card2(
                padding: const EdgeInsets.all(18),
                shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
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

  Widget _option(BuildContext context, String icon, String title, String sub) => Expanded(
        child: Tap(
          scale: 0.96,
          onTap: () => go(context, 'RxReview'),
          child: Card2(
            shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(14)),
                child: Center(child: Sv(icon, size: 22, color: kSapphire)),
              ),
              const SizedBox(height: 12),
              T(title, size: 15, w: 800),
              const SizedBox(height: 2),
              T(sub, size: 13, color: kSub),
            ]),
          ),
        ),
      );

  Widget _saved(BuildContext context, String doc, String sub) => NRow(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: const Color(0xFFF3F6FA), borderRadius: BorderRadius.circular(12)),
          child: const Center(child: Sv('kf6efbc', size: 19, color: kSapphire)),
        ),
        title: doc,
        sub: sub,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        trailing: const T('Use', size: 14, w: 700, color: kSapphire),
        onTap: () => go(context, 'RxReview'),
      );
}
