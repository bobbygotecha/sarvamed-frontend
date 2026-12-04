import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../data/format.dart';
import '../data/wallet.dart';

import '../kit/actions.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';

class ReferralScreen extends ConsumerStatefulWidget {
  const ReferralScreen({super.key});

  @override
  ConsumerState<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends ConsumerState<ReferralScreen> {
  bool _copied = false;
  final Set<String> _nudged = {};

  Widget _glass({required Widget child, EdgeInsets padding = const EdgeInsets.all(18), double radius = 24}) => Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), boxShadow: [sh(0, 16, 40, kShade25)]),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              padding: padding,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                gradient: const LinearGradient(begin: Alignment(-0.3, -1), end: Alignment(0.3, 1), colors: [kWhite16, kWhite05]),
                border: Border.all(color: kWhite20),
              ),
              child: child,
            ),
          ),
        ),
      );

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    HapticFeedback.mediumImpact();
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final sample = ref.watch(sampleModeProvider);
    final rv = ref.watch(referralProvider);
    final r = rv.valueOrNull ?? (sample ? ReferralView.sample : null);
    final balance = ref.watch(walletProvider).valueOrNull?.balance ?? (sample ? WalletView.sample.balance : null);
    final msg = r?.shareText ?? '';
    final you = r?.forYou ?? 0, them = r?.forThem ?? 0;
    Widget friend(String i, String name, String sub, Color ring, Widget trailing) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(shape: BoxShape.circle, color: kWhite12, border: Border.all(color: ring, width: 2)),
              child: Center(child: T(i, size: 13, w: 800, color: Colors.white)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(name, size: 15, w: 700, color: Colors.white),
                T(sub, size: 13, color: kOnDarkDim),
              ]),
            ),
            trailing,
          ]),
        );
    Widget earned() => Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(color: kMint16, borderRadius: BorderRadius.circular(999), border: Border.all(color: kMint35)),
          child: Center(child: T('+ ₹$you', size: 12, w: 800, color: kMintText)),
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
        child: LiquidGlass(height: 34, radius: 999, dark: true, tint: done ? null : const Color(0xF2FFFFFF), padding: const EdgeInsets.symmetric(horizontal: 14), child: Center(child: T(done ? 'Sent' : label, size: 13, w: 700, color: done ? Colors.white : kSapphire))),
      );
    }

    Widget dot(String? i) => Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i != null ? Colors.white : kWhite08,
            border: i != null ? null : Border.all(color: kWhite35, width: 1.5),
            boxShadow: i != null ? [sh(0, 0, 0, kWhite12, spread: 4)] : const [],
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
                  decoration: BoxDecoration(color: kWhite10, borderRadius: BorderRadius.circular(16), border: Border.all(color: kWhite22)),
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
            T(b, size: 12, color: kOnDarkDim, align: TextAlign.center),
          ]),
        );
    const arrow = Padding(padding: EdgeInsets.only(top: 22), child: Sv('k039a88', size: 14, color: kWhite35));

    return NScreen(
      dark: true,
      bg: const Color(0xFF0A182C),
      topBg: kBlack00,
      headerHeight: 80,
      background: Stack(children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.4, -0.88),
                radius: 1.2,
                colors: [kAzure, kSapphire, kNavyDeep, Color(0xFF0A182C)],
                stops: [0, 0.4, 0.78, 1],
              ),
            ),
          ),
        ),
        glow(top: 380, left: -130, size: 360, color: kAzureBright55),
        glow(top: 560, right: -140, size: 380, color: kTeal35),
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
              decoration: BoxDecoration(color: kWhite10, borderRadius: BorderRadius.circular(14), border: Border.all(color: kWhite28)),
              child: const Center(child: Sv('k09c17d', size: 20, color: Colors.white)),
            ),
          ),
          const Expanded(child: T('Refer and earn', size: 16, w: 800, color: Colors.white, align: TextAlign.center, ellipsis: true)),
          Tap(
            scale: 0.94,
            onTap: () => go(context, 'Wallet'),
            child: LiquidGlass(height: 44, radius: 999, dark: true, padding: const EdgeInsets.symmetric(horizontal: 14), child: Row(children: [
                const Sv('k18a810', size: 16, color: Colors.white),
                const SizedBox(width: 7),
                T(balance == null ? '₹—' : rupees(balance), size: 14, w: 700, color: Colors.white)
              ])),
          ),
        ]),
      ),
      slivers: [
        if (r == null)
          box(
            rv.hasError
                ? const SwaraEmpty('Couldn’t load your invite code', body: 'Check your connection and try again.')
                : const SkeletonCard(),
            t: 20,
          )
        else
        box(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Center(child: Bob(dy: 10, ms: 5000, rotate: 0, child: Sv('k3cca20', w: 230, h: 210))),
            const SizedBox(height: 0),
            Center(
              child: Container(
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: kTeal14, borderRadius: BorderRadius.circular(999), border: Border.all(color: kTeal35)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Sv('k4f6e24', size: 13, color: kTealHi),
                  SizedBox(width: 6),
                  T('INVITE AND EARN', size: 12, w: 800, ls: 0.08, color: kTealHi),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            T('Give ₹$them, get ₹$you', size: 34, w: 800, lh: 1.08, ls: -0.035, color: Colors.white, align: TextAlign.center),
            const SizedBox(height: 10),
            Center(
              child: SizedBox(
                width: 310,
                child: you == them
                    ? Rt([
                        const R('When a friend’s first order is delivered, you '),
                        const R('both', w: 700, color: Colors.white),
                        R(' get ₹$you in your SarvaMed Wallet.'),
                      ], size: 15, lh: 1.5, color: kOnDarkHi, align: TextAlign.center)
                    : T('Your friend gets ₹$them off their first order. When it’s delivered, you get ₹$you in your SarvaMed Wallet.',
                        size: 15, lh: 1.5, color: kOnDarkHi, align: TextAlign.center),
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
                  color: kWhite40,
                  fill: kWhite08,
                  child: Container(
                    height: 60,
                    padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
                    child: Row(children: [
                      Expanded(child: T(r.code, size: 21, w: 800, ls: 0.14, color: Colors.white)),
                      Tap(
                        scale: 0.92,
                        haptic: false,
                        onTap: () => _copy(r.code),
                        child: LiquidGlass(height: 44, radius: 12, tint: _copied ? const Color(0x337FE0B4) : null, dark: true, padding: const EdgeInsets.symmetric(horizontal: 14), child: Row(children: [
                            Sv(_copied ? 'k4bdee8' : 'kf798c0', size: 16, color: Colors.white),
                            const SizedBox(width: 6),
                            T(_copied ? 'Copied' : 'Copy', size: 14, w: 800, color: Colors.white),
                          ])),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 16),
                Builder(
                  builder: (c) => Tap(
                    scale: 0.98,
                    onTap: () => shareText(c, msg),
                    child: Container(
                      height: 56,
                      decoration:
                          BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [sh(0, 14, 30, kShade35)]),
                      child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Sv('k3eca36', size: 20, color: Color(0xFF1E8A4C)),
                        SizedBox(width: 12),
                        Flexible(child: T('Invite on WhatsApp', size: 16, w: 800, color: kSapphire, ellipsis: true)),
                        SizedBox(width: 12),
                        Sv('k629699', size: 26),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Row(children: [
                  Expanded(child: Divider(color: kWhite20, height: 1)),
                  Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: T('or', size: 13, w: 600, color: kOnDark)),
                  Expanded(child: Divider(color: kWhite20, height: 1)),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(child: Builder(builder: (c) => _ghost('k4f2eef', 'Message', () => shareText(c, msg)))),
                  const SizedBox(width: 10),
                  Expanded(child: Builder(builder: (c) => _ghost('k060268', 'More apps', () => shareText(c, msg)))),
                ]),
              ]),
            ),
            const SizedBox(height: 16),
            _glass(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const T('You’ve earned', size: 13, color: kOnDark),
                      T(rupees(r.earned.toDouble()), size: 32, w: 800, ls: -0.03, color: Colors.white),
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
                if (!sample) ...[
                  const SizedBox(height: 10),
                  T('${r.referred} friends ordered · ${r.pending} waiting', size: 13, color: kOnDarkHi),
                ] else ...[
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (_, c) => SizedBox(
                    height: 44,
                    child: Stack(alignment: Alignment.centerLeft, children: [
                      Positioned(left: 17, right: 17, child: Container(height: 2, color: kWhite14)),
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
                                begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFE6F0EF), kTealDeep]),
                            boxShadow: [sh(0, 8, 18, kShade35)],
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
                  R('₹250 bonus', w: 700, color: kTealHi),
                  R(' on top.'),
                ], size: 13, lh: 1.5, color: kOnDarkHi),
                ],
              ]),
            ),
            const SizedBox(height: 16),
            _glass(
              padding: const EdgeInsets.fromLTRB(12, 18, 12, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(
                    padding: EdgeInsets.fromLTRB(6, 0, 6, 14), child: T('HOW IT WORKS', size: 12, w: 800, ls: 0.12, color: kOnDarkDim)),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  step('kcb349a', '1', 'Share', 'your code'),
                  arrow,
                  step('k497230', '2', 'Friend orders', '₹$them off for them'),
                  arrow,
                  step('kccbbbb', '3', 'You earn', '₹$you in wallet'),
                ]),
              ]),
            ),
            if (sample) ...[
            const SizedBox(height: 16),
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Row(children: [
                T('YOUR INVITES', size: 12, w: 800, ls: 0.12, color: kOnDarkDim),
                Spacer(),
                T('4 people', size: 13, color: kOnDarkDim),
              ]),
            ),
            _glass(
              padding: EdgeInsets.zero,
              child: Column(children: [
                friend('RM', 'Rahul Mehta', 'Ordered · 18 Nov', kMint, earned()),
                _sep(),
                friend('SI', 'Sneha Iyer', 'Ordered · 20 Oct', kMint, earned()),
                _sep(),
                friend('KR', 'Karthik Rao', 'Joined, no order yet', kGold, nudge('Karthik', 'Remind')),
                _sep(),
                friend('PN', 'Priya Nair', 'Invited 2 days ago', kWhite35, nudge('Priya', 'Resend')),
              ]),
            ),
            ],
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: kWhite06, borderRadius: BorderRadius.circular(16), border: Border.all(color: kWhite14)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 1), child: Sv('k7dff98', size: 17, color: kOnDark)),
                const SizedBox(width: 10),
                Expanded(
                  child: Wrap(children: [
                    const T(
                        'Rewards are added within 24 hours of delivery and can pay up to 20% of an order. Up to 10 rewards a year. Prescription medicines are always sold against a valid prescription. ',
                        size: 12,
                        lh: 1.5,
                        color: kOnDark),
                    Tap(onTap: () => go(context, 'Privacy'), child: const T('Terms', size: 12, lh: 1.5, w: 700, color: kOnDark)),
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

  Widget _sep() => Container(height: 1, margin: const EdgeInsets.only(left: 66, right: 14), color: kWhite10);

  Widget _ghost(String icon, String label, VoidCallback onTap) => Tap(
        scale: 0.96,
        onTap: onTap,
        child: Container(
          height: 52,
          decoration: BoxDecoration(color: kWhite08, borderRadius: BorderRadius.circular(16), border: Border.all(color: kWhite30)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Sv(icon, size: 18, color: Colors.white),
            const SizedBox(width: 8),
            Flexible(child: T(label, size: 15, w: 700, color: Colors.white, ellipsis: true)),
          ]),
        ),
      );
}
