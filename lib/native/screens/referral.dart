import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../kit/actions.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';

const _msg =
    'I order my family’s medicines on SarvaMed. Use my code ANANYA100 and get ₹100 off your first order: https://sarvamed.app/i/ANANYA100';

class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key});

  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  bool _copied = false;
  final Set<String> _nudged = {};

  Widget _glass({required Widget child, EdgeInsets padding = const EdgeInsets.all(18), double radius = 24}) => Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), boxShadow: [sh(0, 16, 40, const Color(0x40040C18))]),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              padding: padding,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                gradient: const LinearGradient(
                    begin: Alignment(-0.3, -1), end: Alignment(0.3, 1), colors: [Color(0x29FFFFFF), Color(0x0DFFFFFF)]),
                border: Border.all(color: const Color(0x33FFFFFF)),
              ),
              child: child,
            ),
          ),
        ),
      );

  Future<void> _copy() async {
    await Clipboard.setData(const ClipboardData(text: 'ANANYA100'));
    HapticFeedback.mediumImpact();
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    Widget friend(String i, String name, String sub, Color ring, Widget trailing) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x1FFFFFFF), border: Border.all(color: ring, width: 2)),
              child: Center(child: T(i, size: 13, w: 800, color: Colors.white)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(name, size: 15, w: 700, color: Colors.white),
                T(sub, size: 13, color: const Color(0xFFB9C7DA)),
              ]),
            ),
            trailing,
          ]),
        );
    Widget earned() => Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
              color: const Color(0x297FD3A8), borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0x597FD3A8))),
          child: const Center(child: T('+ ₹100', size: 12, w: 800, color: Color(0xFF9BE3BE))),
        );
    Widget nudge(String who, String label) {
      final done = _nudged.contains(who);
      return Tap(
        scale: 0.92,
        onTap: done
            ? null
            : () {
                HapticFeedback.mediumImpact();
                setState(() => _nudged.add(who));
                toast(context, 'Reminder sent to $who');
              },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: done ? const Color(0x24FFFFFF) : Colors.white, borderRadius: BorderRadius.circular(999)),
          child: Center(child: T(done ? 'Sent' : label, size: 13, w: 700, color: done ? Colors.white : kSapphire)),
        ),
      );
    }

    Widget dot(String? i) => Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i != null ? Colors.white : const Color(0x14FFFFFF),
            border: i != null ? null : Border.all(color: const Color(0x59FFFFFF), width: 1.5),
            boxShadow: i != null ? [sh(0, 0, 0, const Color(0x1FFFFFFF), spread: 4)] : const [],
          ),
          child: Center(child: T(i ?? '', size: 11, w: 800, color: kSapphire)),
        );
    Widget step(String icon, String n, String a, String b) => Expanded(
          child: Column(children: [
            SizedBox(
              width: 48,
              height: 48,
              child: Stack(clipBehavior: Clip.none, children: [
                Container(
                  decoration: BoxDecoration(
                      color: const Color(0x1AFFFFFF),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0x38FFFFFF))),
                  child: Center(child: Sv(icon, size: 21, color: Colors.white)),
                ),
                Positioned(
                  top: -6,
                  right: -6,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: kTeal),
                    child: Center(child: T(n, size: 11, w: 800)),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            T(a, size: 13, w: 800, color: Colors.white, align: TextAlign.center),
            T(b, size: 12, color: const Color(0xFFB9C7DA), align: TextAlign.center),
          ]),
        );
    const arrow = Padding(padding: EdgeInsets.only(top: 22), child: Sv('k039a88', size: 14, color: Color(0x59FFFFFF)));

    return NScreen(
      dark: true,
      bg: const Color(0xFF0A182C),
      topBg: const Color(0x00000000),
      headerHeight: 80,
      background: Stack(children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.4, -0.88),
                radius: 1.2,
                colors: [kAzure, kSapphire, Color(0xFF0D1E36), Color(0xFF0A182C)],
                stops: [0, 0.4, 0.78, 1],
              ),
            ),
          ),
        ),
        glow(top: 380, left: -130, size: 360, color: const Color(0x8C4678C8)),
        glow(top: 560, right: -140, size: 380, color: const Color(0x59B4CCCB)),
      ]),
      header: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Row(children: [
          Tap(
            scale: 0.92,
            onTap: () => back(context),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: const Color(0x1AFFFFFF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0x47FFFFFF))),
              child: const Center(child: Sv('k09c17d', size: 20, color: Colors.white)),
            ),
          ),
          const Expanded(child: T('Refer and earn', size: 16, w: 800, color: Colors.white, align: TextAlign.center)),
          Tap(
            scale: 0.94,
            onTap: () => go(context, 'Wallet'),
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                  color: const Color(0x1AFFFFFF),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0x47FFFFFF))),
              child: const Row(children: [
                Sv('k18a810', size: 16, color: Colors.white),
                SizedBox(width: 7),
                T('₹420', size: 14, w: 700, color: Colors.white)
              ]),
            ),
          ),
        ]),
      ),
      slivers: [
        box(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Center(child: Bob(dy: 10, ms: 5000, rotate: 0, child: Sv('k3cca20', w: 230, h: 210))),
            const SizedBox(height: 0),
            Center(
              child: Container(
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                    color: const Color(0x24B4CCCB),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0x59B4CCCB))),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Sv('k4f6e24', size: 13, color: Color(0xFFD2E3E2)),
                  SizedBox(width: 6),
                  T('INVITE AND EARN', size: 12, w: 800, ls: 0.08, color: Color(0xFFD2E3E2)),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            const T('Give ₹100, get ₹100', size: 34, w: 800, lh: 1.08, ls: -0.035, color: Colors.white, align: TextAlign.center),
            const SizedBox(height: 10),
            const Center(
              child: SizedBox(
                width: 310,
                child: Rt([
                  R('When a friend’s first order is delivered, you '),
                  R('both', w: 700, color: Colors.white),
                  R(' get ₹100 in your SarvaMed Wallet.'),
                ], size: 15, lh: 1.5, color: Color(0xFFD6E0EE), align: TextAlign.center),
              ),
            ),
            const SizedBox(height: 22),
            _glass(
              radius: 28,
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const T('Your invite code', size: 13, w: 700, color: kMist),
                const SizedBox(height: 8),
                Dashed(
                  radius: 16,
                  color: const Color(0x66FFFFFF),
                  fill: const Color(0x14FFFFFF),
                  child: Container(
                    height: 60,
                    padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
                    child: Row(children: [
                      const Expanded(child: T('ANANYA100', size: 21, w: 800, ls: 0.14, color: Colors.white)),
                      Tap(
                        scale: 0.92,
                        haptic: false,
                        onTap: _copy,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                              color: _copied ? const Color(0x337FD3A8) : const Color(0x29FFFFFF), borderRadius: BorderRadius.circular(12)),
                          child: Row(children: [
                            Sv(_copied ? 'k4bdee8' : 'kf798c0', size: 16, color: Colors.white),
                            const SizedBox(width: 6),
                            T(_copied ? 'Copied' : 'Copy', size: 14, w: 800, color: Colors.white),
                          ]),
                        ),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 16),
                Builder(
                  builder: (c) => Tap(
                    scale: 0.98,
                    onTap: () => shareText(c, _msg),
                    child: Container(
                      height: 56,
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [sh(0, 14, 30, const Color(0x59040C18))]),
                      child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Sv('k3eca36', size: 20, color: Color(0xFF1E8A4C)),
                        SizedBox(width: 12),
                        T('Invite on WhatsApp', size: 16, w: 800, color: kSapphire),
                        SizedBox(width: 12),
                        Sv('k629699', size: 26),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Row(children: [
                  Expanded(child: Divider(color: Color(0x33FFFFFF), height: 1)),
                  Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: T('or', size: 13, w: 600, color: Color(0xFFC4D0E0))),
                  Expanded(child: Divider(color: Color(0x33FFFFFF), height: 1)),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(child: Builder(builder: (c) => _ghost('k4f2eef', 'Message', () => shareText(c, _msg)))),
                  const SizedBox(width: 10),
                  Expanded(child: Builder(builder: (c) => _ghost('k060268', 'More apps', () => shareText(c, _msg)))),
                ]),
              ]),
            ),
            const SizedBox(height: 16),
            _glass(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('You’ve earned', size: 13, color: Color(0xFFC4D0E0)),
                      T('₹200', size: 32, w: 800, ls: -0.03, color: Colors.white),
                    ]),
                  ),
                  Tap(
                    onTap: () => go(context, 'Wallet'),
                    child: const Padding(
                      padding: EdgeInsets.only(bottom: 6),
                      child: Row(children: [
                        T('View wallet', size: 14, w: 700, color: Colors.white),
                        SizedBox(width: 4),
                        Sv('ka012b3', size: 15, color: Colors.white)
                      ]),
                    ),
                  ),
                ]),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (_, c) => SizedBox(
                    height: 44,
                    child: Stack(alignment: Alignment.centerLeft, children: [
                      Positioned(left: 17, right: 17, child: Container(height: 2, color: const Color(0x24FFFFFF))),
                      Positioned(left: 17, width: (c.maxWidth - 34) * 0.25, child: Container(height: 2, color: Colors.white)),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        dot('RM'),
                        dot('SI'),
                        dot(null),
                        dot(null),
                        dot(null),
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: const LinearGradient(
                                begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFE6F0EF), Color(0xFF8FB1AF)]),
                            boxShadow: [sh(0, 8, 18, const Color(0x59040C18))],
                          ),
                          child: const Center(child: Sv('kb2f850', size: 20, color: kInk)),
                        ),
                      ]),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
                const Rt([
                  R('3 more friends', w: 700, color: Colors.white),
                  R(' and you unlock a '),
                  R('₹250 bonus', w: 700, color: Color(0xFFD2E3E2)),
                  R(' on top.'),
                ], size: 13, lh: 1.5, color: Color(0xFFD6E0EE)),
              ]),
            ),
            const SizedBox(height: 16),
            _glass(
              padding: const EdgeInsets.fromLTRB(12, 18, 12, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(
                    padding: EdgeInsets.fromLTRB(6, 0, 6, 14),
                    child: T('HOW IT WORKS', size: 12, w: 800, ls: 0.12, color: Color(0xFFB9C7DA))),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  step('kcb349a', '1', 'Share', 'your code'),
                  arrow,
                  step('k497230', '2', 'Friend orders', '₹100 off for them'),
                  arrow,
                  step('kccbbbb', '3', 'You earn', '₹100 in wallet'),
                ]),
              ]),
            ),
            const SizedBox(height: 16),
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Row(children: [
                T('YOUR INVITES', size: 12, w: 800, ls: 0.12, color: Color(0xFFB9C7DA)),
                Spacer(),
                T('4 people', size: 13, color: Color(0xFFB9C7DA)),
              ]),
            ),
            _glass(
              padding: EdgeInsets.zero,
              child: Column(children: [
                friend('RM', 'Rahul Mehta', 'Ordered · 18 Nov', kMint, earned()),
                _sep(),
                friend('SI', 'Sneha Iyer', 'Ordered · 20 Oct', kMint, earned()),
                _sep(),
                friend('KR', 'Karthik Rao', 'Joined, no order yet', const Color(0xFFE9C08F), nudge('Karthik', 'Remind')),
                _sep(),
                friend('PN', 'Priya Nair', 'Invited 2 days ago', const Color(0x59FFFFFF), nudge('Priya', 'Resend')),
              ]),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: const Color(0x0FFFFFFF),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0x24FFFFFF))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 1), child: Sv('k7dff98', size: 17, color: Color(0xFFC4D0E0))),
                const SizedBox(width: 10),
                Expanded(
                  child: Wrap(children: [
                    const T(
                        'Rewards are added within 24 hours of delivery and can pay up to 20% of an order. Up to 10 rewards a year. Prescription medicines are always sold against a valid prescription. ',
                        size: 12,
                        lh: 1.5,
                        color: Color(0xFFC4D0E0)),
                    Tap(onTap: () => go(context, 'Privacy'), child: const T('Terms', size: 12, lh: 1.5, w: 700, color: Color(0xFFC4D0E0))),
                  ]),
                ),
              ]),
            ),
          ]),
          b: 20,
        ),
      ],
    );
  }

  Widget _sep() => Container(height: 1, margin: const EdgeInsets.only(left: 66, right: 14), color: const Color(0x1AFFFFFF));

  Widget _ghost(String icon, String label, VoidCallback onTap) => Tap(
        scale: 0.96,
        onTap: onTap,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
              color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x4DFFFFFF))),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Sv(icon, size: 18, color: Colors.white),
            const SizedBox(width: 8),
            T(label, size: 15, w: 700, color: Colors.white),
          ]),
        ),
      );
}
