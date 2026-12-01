import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../kit/actions.dart';
import '../kit/kit.dart';
import '../kit/rx_paper.dart';
import '../nav.dart';

class RxViewerScreen extends StatelessWidget {
  const RxViewerScreen({super.key});

  void _zoom(BuildContext context) {
    HapticFeedback.lightImpact();
    Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0xF20E0E10),
      transitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (c, _, __) => const _Zoom(),
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: child),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    Widget med(int n, String name, String sub, String dose, {bool line = true}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(border: line ? const Border(top: BorderSide(color: kLine)) : null),
          child: Row(children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(8)),
              child: Center(child: T('$n', size: 12, w: 800, color: kSapphire)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(name, size: 15, w: 700),
                T(sub, size: 12, color: kSub),
              ]),
            ),
            T(dose, size: 13, w: 800, color: kSapphire),
          ]),
        );
    Widget stat(String label, Widget value, String sub) => Expanded(
          child: Card2(
            padding: const EdgeInsets.all(14),
            shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(label, size: 12, w: 700, color: kSub),
              const SizedBox(height: 4),
              value,
              T(sub, size: 12, color: kSub),
            ]),
          ),
        );
    return NScreen(
      headerHeight: 84,
      header: TopBar(
        title: 'Prescription',
        titleSize: 19,
        sub: 'Papa · Dr. Meera Rao · 18 Nov 2026',
        actions: [IconSquare('kdcb30b', onTap: () => toast(context, 'Saved to Files'))],
      ),
      bottom: SheetBar(
        child: Row(children: [
          Expanded(
            flex: 2,
            child: Builder(
              builder: (c) => SecondaryButton('Share', icon: const Sv('k74686c', size: 17, color: kSapphire), onTap: () => shareText(c, 'Papa’s prescription from Dr. Meera Rao (18 Nov 2026), shared from SarvaMed')),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(flex: 3, child: PrimaryButton('Order medicines', icon: const Sv('k1fe728', size: 18, color: Colors.white), onTap: () => go(context, 'RxCart'))),
        ]),
      ),
      slivers: [
        box(
          VStack(gap: 16, [
            Tap(
              scale: 0.98,
              haptic: false,
              onTap: () => _zoom(context),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: const Color(0xFFE4EAF2), borderRadius: BorderRadius.circular(22)),
                child: Stack(children: [
                  Center(
                    child: Hero(
                      tag: 'rx-paper',
                      child: Container(
                        width: 240,
                        height: 321,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), boxShadow: [sh(0, 12, 28, const Color(0x2E10243E))]),
                        child: const FittedBox(child: RxPaper()),
                      ),
                    ),
                  ),
                  const Positioned(
                    right: -6,
                    bottom: -6,
                    child: Pill('Tap to zoom', bg: Color(0xD110243E), fg: Colors.white, h: 30, icon: Sv('k1351a2', size: 13, color: Colors.white)),
                  ),
                ]),
              ),
            ),
            Row(children: [
              stat(
                'STATUS',
                const Row(children: [
                  Sv('k931f87', size: 15, color: Color(0xFF1E6B45)),
                  SizedBox(width: 6),
                  T('Valid', size: 15, w: 800, color: Color(0xFF1E6B45)),
                ]),
                'until 18 May 2027',
              ),
              const SizedBox(width: 10),
              stat('USED IN', const T('2 orders', size: 15, w: 800), 'last on 26 Nov'),
            ]),
            Card2(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(padding: EdgeInsets.only(top: 12, bottom: 2), child: T('Medicines', size: 16, w: 800)),
                med(1, 'Telmisartan 40 mg', 'After breakfast · 30 days', '1-0-0', line: false),
                med(2, 'Metformin 500 mg', 'After meals · 30 days', '1-0-1'),
                med(3, 'Atorvastatin 10 mg', 'At night · 30 days', '0-0-1'),
              ]),
            ),
            Card2(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: const Color(0xFFE3F1EA), borderRadius: BorderRadius.circular(12)),
                  child: const Center(child: Sv('k5152ef', size: 19, color: Color(0xFF1E6B45))),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T('Verified by Priya N., B.Pharm', size: 15, w: 700),
                    T('26 Nov 2026, 4:16 PM', size: 13, color: kSub),
                  ]),
                ),
              ]),
            ),
          ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }
}

/// Full-screen pinch-to-zoom view of the prescription; swipe down or tap ✕ to close.
class _Zoom extends StatefulWidget {
  const _Zoom();
  @override
  State<_Zoom> createState() => _ZoomState();
}

class _ZoomState extends State<_Zoom> {
  double _drag = 0;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final w = MediaQuery.sizeOf(context).width - 32;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: GestureDetector(
        onVerticalDragUpdate: (d) => setState(() => _drag = (_drag + d.delta.dy).clamp(0, 400)),
        onVerticalDragEnd: (d) {
          if (_drag > 120 || d.velocity.pixelsPerSecond.dy > 800) {
            Navigator.pop(context);
          } else {
            setState(() => _drag = 0);
          }
        },
        child: Stack(children: [
          Positioned.fill(
            child: Opacity(
              opacity: (1 - _drag / 500).clamp(0.3, 1),
              child: const ColoredBox(color: Color(0xFF0E0E10)),
            ),
          ),
          Positioned.fill(
            child: Transform.translate(
              offset: Offset(0, _drag),
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: Center(
                  child: Hero(
                    tag: 'rx-paper',
                    child: SizedBox(width: w, height: w * 310 / 232, child: const FittedBox(child: RxPaper())),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: top + 12,
            right: 16,
            child: Tap(
              onTap: () => Navigator.pop(context),
              child: Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x2EFFFFFF)),
                child: const Center(child: Sv('k4b8ed7', size: 18, color: Colors.white)),
              ),
            ),
          ),
          Positioned(
            bottom: MediaQuery.paddingOf(context).bottom + 16,
            left: 0,
            right: 0,
            child: const T('Pinch to zoom · swipe down to close', size: 13, color: Color(0xFFC9D6EA), align: TextAlign.center),
          ),
        ]),
      ),
    );
  }
}
