import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_controller.dart';
import '../kit/kit.dart';
import '../nav.dart';

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  bool _lock = true;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return NScreen(
      underStatusBar: true,
      darkTop: true,
      extraBottom: 96,
      slivers: [
        SliverToBoxAdapter(child: _hero(context, top)),
        box(
          VStack(gap: 20, [
            FadeIn(child: _tiles(context)),
            FadeIn(delay: const Duration(milliseconds: 50), child: _saved(context)),
            FadeIn(
              delay: const Duration(milliseconds: 100),
              child: NGroup(title: 'WALLET AND REWARDS', [
                NRow(
                  icon: 'kb84c34',
                  title: 'SarvaMed Wallet',
                  sub: 'Cash ₹252 · Rewards ₹168',
                  trailing: const T('₹420', size: 15, w: 800),
                  onTap: () => go(context, 'Wallet'),
                ),
                NRow(
                  icon: 'kc9ef61',
                  title: 'Refer and earn',
                  sub: 'Give ₹100, get ₹100',
                  trailing: const Pill('₹200 earned', bg: kGreenTint, fg: kGreen, h: 26, w: 800),
                  onTap: () => go(context, 'Referral'),
                ),
              ]),
            ),
            FadeIn(
              delay: const Duration(milliseconds: 150),
              child: NGroup(title: 'SETTINGS', [
                NRow(
                    icon: 'kaac9a5',
                    title: 'Notifications',
                    sub: 'Orders, refills and dose reminders',
                    chevron: true,
                    onTap: () => go(context, 'NotifSettings')),
                NRow(
                  icon: 'k8998a8',
                  title: 'Language',
                  sub: 'English',
                  trailing: const T('Change', size: 14, w: 700, color: kSapphire),
                  onTap: () => go(context, 'Language'),
                ),
                NRow(
                  icon: 'k46c6c5',
                  title: 'App lock',
                  sub: 'Face ID to open SarvaMed',
                  trailing: NSwitch(value: _lock, onChanged: (v) => setState(() => _lock = v)),
                  onTap: () => setState(() => _lock = !_lock),
                ),
                NRow(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(12)),
                    alignment: Alignment.center,
                    child: const T('Aa', size: 15, w: 800, color: kSapphire),
                  ),
                  title: 'Easy mode',
                  sub: 'Bigger text and a simpler home for parents',
                  chevron: true,
                  onTap: () => go(context, 'HomeElder'),
                ),
              ]),
            ),
            FadeIn(
              delay: const Duration(milliseconds: 200),
              child: NGroup(title: 'HEALTH AND PRIVACY', [
                NRow(icon: 'k1e95e6', title: 'ABHA health ID', sub: '91-4821-7730-0012', chevron: true, onTap: () => go(context, 'ABHA')),
                NRow(
                    icon: 'k5152ef',
                    title: 'Privacy and data',
                    sub: 'Permissions, download or delete',
                    chevron: true,
                    onTap: () => go(context, 'Privacy')),
                NRow(
                    icon: 'kf6efbc',
                    title: 'Our pharmacy',
                    sub: 'Licences and pharmacists',
                    chevron: true,
                    onTap: () => go(context, 'Pharmacy')),
              ]),
            ),
            Tap(
              scale: 0.98,
              onTap: () async {
                if (!await confirm(context, 'Log out?', 'You can sign back in with your mobile number.', ok: 'Log out', destructive: true))
                  return;
                await ref.read(authStateProvider).signOut();
                if (context.mounted) context.go('/login');
              },
              child: Container(
                height: 52,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: cardShadow),
                child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Sv('k7185ff', size: 18, color: Color(0xFFA23B3B)),
                  SizedBox(width: 8),
                  T('Log out', size: 15, w: 700, color: Color(0xFFA23B3B)),
                ]),
              ),
            ),
            const T('SarvaMed 1.0.0 · Made with care in Bengaluru', size: 12, color: kMuted, align: TextAlign.center),
          ]),
          t: 22,
        ),
      ],
    );
  }

  Widget _hero(BuildContext context, double top) => Stack(clipBehavior: Clip.none, children: [
        const Positioned(left: 0, right: 0, top: -600, height: 640, child: ColoredBox(color: kNavyDeep)),
        Layered(
          clipBehavior: Clip.antiAlias,
          padding: EdgeInsets.fromLTRB(20, 22 + top, 20, 20),
          base: const BoxDecoration(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [kNavyDeep, kNavy, kNavyMid],
              stops: [0, 0.55, 1],
            ),
          ),
          overlay: const BoxDecoration(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            gradient: RadialGradient(center: Alignment(0.7, -1), radius: 1, colors: [Color(0x992A5590), Color(0x002A5590)]),
          ),
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(
              right: -80,
              top: -62 - top,
              child: Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x2EB4CCCB)))),
            ),
            Positioned(
              right: -40,
              top: -22 - top,
              child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x1FB4CCCB)))),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Expanded(child: T('Profile', size: 28, w: 800, ls: -0.025, color: Colors.white)),
                Tap(
                  scale: 0.92,
                  onTap: () => go(context, 'NotifSettings'),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0x1AFFFFFF),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0x29FFFFFF)),
                    ),
                    child: const Center(child: Sv('k7b58aa', size: 20, color: Colors.white)),
                  ),
                ),
              ]),
              const SizedBox(height: 18),
              Row(children: [
                Tap(
                  scale: 0.95,
                  onTap: () => go(context, 'EditProfile'),
                  child: Stack(clipBehavior: Clip.none, children: [
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: kTeal, width: 3),
                        gradient:
                            const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kPaper, Color(0xFFDCE6F0)]),
                      ),
                      alignment: Alignment.center,
                      child: const T('AS', size: 26, w: 800, color: kSapphire),
                    ),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: kNavy, width: 3)),
                        child: const Center(child: Sv('keff6c6', size: 13, color: kSapphire)),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const T('Ananya Sharma', size: 22, w: 800, ls: -0.015, color: Colors.white),
                    const SizedBox(height: 2),
                    const T('+91 98765 43210', size: 14, color: kOnDark),
                    const SizedBox(height: 8),
                    Pill('ABHA ID linked',
                        bg: const Color(0x297FD3A8), fg: kMint, h: 26, w: 800, icon: const Sv('k4bdee8', size: 13, color: kMint)),
                  ]),
                ),
              ]),
              const SizedBox(height: 18),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0x14FFFFFF),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0x1FFFFFFF)),
                ),
                child: IntrinsicHeight(
                  child: Row(children: [
                    _stat(context, '3', 'Family', 'FamilyHub'),
                    Container(width: 1, color: const Color(0x1FFFFFFF)),
                    _stat(context, '4', 'Orders', 'Orders'),
                    Container(width: 1, color: const Color(0x1FFFFFFF)),
                    _stat(context, '6', 'Records', 'Records'),
                  ]),
                ),
              ),
            ]),
          ]),
        ),
      ]);

  Widget _stat(BuildContext context, String n, String label, String to) => Expanded(
        child: Tap(
          scale: 0.94,
          onTap: () => go(context, to),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            child: Column(children: [
              T(n, size: 20, w: 800, color: Colors.white),
              T(label, size: 12, color: kOnDark),
            ]),
          ),
        ),
      );

  Widget _tiles(BuildContext context) {
    Widget tile(String icon, String title, String sub, String to, {bool dark = false, bool dot = false}) => Expanded(
          child: Tap(
            scale: 0.96,
            onTap: () => go(context, to),
            child: Container(
              constraints: const BoxConstraints(minHeight: 118),
              padding: const EdgeInsets.all(16),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                color: dark ? null : Colors.white,
                gradient:
                    dark ? const LinearGradient(begin: Alignment(-0.5, -1), end: Alignment(0.5, 1), colors: [kSapphire, kNavy]) : null,
                boxShadow: [dark ? sh(0, 14, 28, const Color(0x3810243E)) : sh(0, 6, 18, const Color(0x0F10243E))],
              ),
              child: Stack(clipBehavior: Clip.none, children: [
                if (dark)
                  Positioned(
                    right: -44,
                    bottom: -44,
                    child: Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x38B4CCCB)))),
                  ),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: dark ? const Color(0x24FFFFFF) : kBlueTint,
                        border: dark ? Border.all(color: const Color(0x2EFFFFFF)) : null,
                      ),
                      child: Center(child: Sv(icon, size: 21, color: dark ? Colors.white : kSapphire)),
                    ),
                    const Spacer(),
                    Sv(dark ? 'k2f45b7' : 'k619d45', size: 18, color: dark ? Colors.white : const Color(0xFF93A7C4)),
                  ]),
                  const SizedBox(height: 18),
                  T(title, size: 16, w: 800, ls: -0.01, color: dark ? Colors.white : kInk),
                  const SizedBox(height: 2),
                  Row(children: [
                    if (dot) ...[
                      Container(width: 7, height: 7, decoration: const BoxDecoration(shape: BoxShape.circle, color: kMint)),
                      const SizedBox(width: 6),
                    ],
                    Flexible(child: T(sub, size: 13, color: dark ? kOnDark : kSub, ellipsis: true)),
                  ]),
                ]),
              ]),
            ),
          ),
        );
    return VStack(gap: 12, [
      IntrinsicHeight(
        child: HStack(gap: 12, cross: CrossAxisAlignment.stretch, [
          tile('k4d7b0e', 'Orders', '1 on the way', 'Orders', dark: true, dot: true),
          tile('kaa5704', 'Addresses', '3 saved', 'Addresses'),
        ]),
      ),
      IntrinsicHeight(
        child: HStack(gap: 12, cross: CrossAxisAlignment.stretch, [
          tile('kd26d86', 'Payments', 'GPay, HDFC card', 'Payments'),
          tile('k03f95d', 'Help', 'Pharmacist on chat', 'Help'),
        ]),
      ),
    ]);
  }

  Widget _saved(BuildContext context) => Tap(
        scale: 0.98,
        onTap: () => go(context, 'Orders'),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white),
            gradient:
                const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFEDF2F9), Color(0xFFDCE6F3)]),
          ),
          child: HStack(gap: 14, [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: softShadow),
              child: const Center(child: Sv('k92aada', size: 21, color: kGreen)),
            ),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T('You’ve saved this year', size: 13, color: kBody),
                T('₹1,840', size: 22, w: 800, ls: -0.015),
              ]),
            ),
            const T('Details', size: 13, w: 700, color: kSapphire),
          ]),
        ),
      );
}
