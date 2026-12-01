import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../features/home/swara_sheet.dart';
import '../kit/kit.dart';
import '../nav.dart';

class MedDetailScreen extends StatefulWidget {
  const MedDetailScreen({super.key});

  @override
  State<MedDetailScreen> createState() => _MedDetailScreenState();
}

class _MedDetailScreenState extends State<MedDetailScreen> {
  int _pack = 0;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context).bottom;
    return Stack(children: [
      NScreen(
        underStatusBar: true,
        bottom: Container(
          padding: EdgeInsets.fromLTRB(20, 14, 20, pad > 0 ? pad : 22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            boxShadow: [sh(0, -10, 30, const Color(0x1410243E))],
          ),
          child: PrimaryButton(
            'Add with prescription',
            icon: const Sv('kdd8c7f', size: 19, color: Colors.white),
            onTap: () => go(context, 'RxUpload'),
          ),
        ),
        slivers: [
          SliverToBoxAdapter(child: _hero(context)),
          box(
            VStack(gap: 16, [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Pill('Rx', bg: Color(0xFFFDF1E4), fg: Color(0xFF995800), w: 800, padX: 9),
                  SizedBox(width: 8),
                  Pill('In stock', bg: Color(0xFFE3F1EA), fg: Color(0xFF1E6B45), w: 800, padX: 9),
                ]),
                const SizedBox(height: 10),
                const T('Telmisartan 40 mg Tablet', size: 24, w: 800, ls: -0.02, lh: 1.2),
                const SizedBox(height: 4),
                const T('Telma 40 · Glenmark Pharmaceuticals', size: 14, color: kSub),
                const SizedBox(height: 12),
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: T(_pack == 0 ? '₹142' : '₹270', key: ValueKey(_pack), size: 26, w: 800),
                  ),
                  const SizedBox(width: 8),
                  T(_pack == 0 ? '₹168' : '₹336', size: 14, color: kMuted, decoration: TextDecoration.lineThrough),
                  const SizedBox(width: 8),
                  T(_pack == 0 ? '15% off' : '20% off', size: 14, w: 800, color: const Color(0xFF1E6B45)),
                ]),
              ]),
              HStack(gap: 10, [_packCard(0, '15 tablets', '₹142'), _packCard(1, '30 tablets', '₹270')]),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFDF6EE),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFF3DFC6)),
                ),
                child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Sv('k464199', size: 20),
                  SizedBox(width: 12),
                  Expanded(
                    child: Rt([
                      R('Prescription required. ', w: 700, color: kInk),
                      R('Add a valid prescription and a pharmacist will check it before dispatch.'),
                    ], size: 13, lh: 1.5, color: Color(0xFF2A3A52)),
                  ),
                ]),
              ),
              _link(context, 'kcc6638', null, 'Same salt, lower price', 'Telmisartan 40 by Cipla · ₹64', 'Search', subGreen: true),
              _link(context, 'k5152ef', 'Sold and dispatched by', 'SarvaMed Pharmacy, Koramangala', null, 'Pharmacy'),
              const Expand(
                title: 'About this medicine',
                child: T('Telmisartan lowers high blood pressure by relaxing blood vessels. It also lowers the risk of heart attack and stroke.',
                    size: 14, lh: 1.55, color: Color(0xFF33445C)),
              ),
              const Expand(
                title: 'How to take it',
                child: T('Take once a day at the same time, with or without food. Don’t stop suddenly without asking your doctor.',
                    size: 14, lh: 1.55, color: Color(0xFF33445C)),
              ),
              const Expand(
                title: 'Side effects',
                child: T('Dizziness, back pain or a blocked nose. Tell your doctor if you feel faint or notice swelling.',
                    size: 14, lh: 1.55, color: Color(0xFF33445C)),
              ),
            ]),
            t: 20,
          ),
        ],
      ),
      Positioned(
        right: 16,
        bottom: (pad > 0 ? pad : 22) + 14 + 56 + 16,
        child: SwaraPill('Ask about this', onTap: () => showSwaraSheet(context, firstName: 'Ananya')),
      ),
    ]);
  }

  Widget _hero(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      height: 300 + top,
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, 0.1),
          radius: 0.8,
          colors: [Colors.white, Color(0xFFE9EEF5), Color(0xFFDFE6F0)],
          stops: [0, 0.7, 1],
        ),
      ),
      child: Stack(children: [
        Positioned(
          top: top + 18,
          left: 20,
          right: 20,
          child: Row(children: [
            const BackSquare(),
            const Spacer(),
            IconSquare('ke5061a', onTap: () => go(context, 'RxCart')),
          ]),
        ),
        Positioned.fill(
          top: top + 30,
          child: const Center(child: Bob(dy: 8, ms: 5000, rotate: 0, child: Sv('k712b02', w: 210, h: 150))),
        ),
      ]),
    );
  }

  Widget _packCard(int i, String title, String price) => Expanded(
        child: Tap(
          scale: 0.97,
          haptic: false,
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _pack = i);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _pack == i ? kSapphire : const Color(0xFFE1E7F0), width: 1.5),
              boxShadow: _pack == i ? [sh(0, 8, 18, const Color(0x1F193A65))] : null,
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(title, size: 14, w: 700),
              T(price, size: 13, color: kSub),
            ]),
          ),
        ),
      );

  Widget _link(BuildContext context, String icon, String? kicker, String title, String? sub, String to, {bool subGreen = false}) => Tap(
        scale: 0.98,
        onTap: () => go(context, to),
        child: Card2(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
          child: HStack(gap: 12, [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: const Color(0xFFE3F1EA), borderRadius: BorderRadius.circular(12)),
              child: Center(child: Sv(icon, size: 19, color: const Color(0xFF1E6B45))),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (kicker != null) T(kicker, size: 13, color: kSub),
                T(title, size: 15, w: 700),
                if (sub != null) T(sub, size: 13, w: subGreen ? 600 : 400, color: subGreen ? const Color(0xFF1E6B45) : kSub),
              ]),
            ),
            const Sv('k619d45', size: 18, color: Color(0xFF93A7C4)),
          ]),
        ),
      );
}
