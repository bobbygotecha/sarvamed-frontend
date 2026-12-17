import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
import '../../core/device/app_lock.dart';
import '../../core/i18n.dart';
import '../../core/live_config.dart';
import '../../core/providers.dart';
import '../../features/auth/auth_controller.dart';
import '../data/addresses.dart';
import '../data/family.dart';
import '../data/format.dart';
import '../data/wallet.dart';
import '../data/orders.dart';
import '../data/records.dart';
import '../kit/fading_tabs.dart';
import '../kit/actions.dart';
import '../kit/brand_logo.dart';
import 'config_gate.dart' show storeLink;
import '../kit/hero.dart';
import '../kit/kit.dart';
import 'easy_mode.dart';
import '../nav.dart';

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {

  Future<void> _setLock(bool v) async {
    final now = await AppLock.set(v);
    if (!mounted) return;
    if (now != v) {
      toast(context, 'Face ID isn’t set up on this phone');
    } else {
      toast(context, v ? 'App lock is on' : 'App lock is off');
    }
  }

  /// Your linked ABHA number, or "Not linked yet".
  String _abhaLine() {
    final self = (ref.watch(familyProvider).valueOrNull ?? const <Member>[]).where((m) => m.isSelf).firstOrNull;
    final a = self == null ? null : abhaFor(ref.watch(abhaLinksProvider).valueOrNull, self.id);
    return a == null ? tr('Not linked yet') : '${a['abhaNumber'] ?? a['abhaAddress']}';
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(liveConfigProvider);
    final sample = ref.watch(sampleModeProvider);
    final wallet = sample ? WalletView.sample : ref.watch(walletProvider).valueOrNull;
    final refer = sample ? ReferralView.sample : ref.watch(referralProvider).valueOrNull;
    return NScreen(
      underStatusBar: true,
      darkTop: true,
      extraBottom: 96,
      slivers: [
        SliverToBoxAdapter(child: _hero(context)),
        box(
          VStack(gap: 20, [
            FadeIn(child: _tiles(context)),
            if (ref.watch(sampleModeProvider)) FadeIn(delay: const Duration(milliseconds: 50), child: _saved(context)),
            if (live.on(Feature.wallet) || live.on(Feature.referral)) FadeIn(
              delay: const Duration(milliseconds: 100),
              child: NGroup(title: 'WALLET AND REWARDS', [
                if (live.on(Feature.wallet)) NRow(
                  icon: 'kb84c34',
                  title: 'SarvaMed Wallet',
                  sub: wallet == null ? 'Balance and history' : '${tr('Cash')} ${rupees(wallet.cash)} · ${tr('Rewards')} ${rupees(wallet.rewards)}',
                  trailing: wallet == null ? null : T(rupees(wallet.balance), size: 15, w: 800),
                  onTap: () => go(context, 'Wallet'),
                ),
                if (live.on(Feature.referral)) NRow(
                  icon: 'kc9ef61',
                  title: 'Refer and earn',
                  sub: refer == null ? 'Invite friends, earn wallet money' : 'Give ₹${refer.forThem}, get ₹${refer.forYou}',
                  trailing: refer != null && refer.earned > 0 ? Pill('₹${refer.earned} earned', bg: kGreenTint, fg: kGreen, h: 26, w: 800) : null,
                  onTap: () => go(context, 'Referral'),
                ),
              ]),
            ),
            FadeIn(
              delay: const Duration(milliseconds: 150),
              child: NGroup(title: 'SETTINGS', [
                if (live.canUpdate(appVersion))
                  NRow(
                    icon: 'k2f45b7',
                    title: 'Update available',
                    sub: '${tr('Version')} ${live.latestVersion}',
                    trailing: const T('Update', size: 14, w: 700, color: kSapphire),
                    onTap: () => openUrl(storeLink(live.storeUrl)),
                  ),
                NRow(
                    icon: 'kaac9a5',
                    title: 'Notifications',
                    sub: 'Orders, refills and dose reminders',
                    chevron: true,
                    onTap: () => go(context, 'NotifSettings')),
                // TEMPORARY, while we compare tab animations. i18n: keep
                ValueListenableBuilder<TabMotion>(
                  valueListenable: TabMotion.current,
                  builder: (_, m, __) => NRow(
                    icon: 'k8998a8',
                    title: 'Tab animation (testing)', // i18n: keep
                    sub: 'Tap to try the next one', // i18n: keep
                    trailing: T(m.label, size: 14, w: 700, color: kSapphire),
                    onTap: TabMotion.next,
                  ),
                ),
                NRow(
                  icon: 'k8998a8',
                  title: 'Language',
                  sub: switch (appLang.value) { 'hi' => 'हिन्दी', 'gu' => 'ગુજરાતી', _ => 'English' },
                  trailing: const T('Change', size: 14, w: 700, color: kSapphire),
                  onTap: () => go(context, 'Language'),
                ),
                if (live.on(Feature.appLock)) ValueListenableBuilder<bool>(
                  valueListenable: AppLock.on,
                  builder: (_, on, __) => NRow(
                    icon: 'k46c6c5',
                    title: 'App lock',
                    sub: on ? 'Face ID needed to open SarvaMed' : 'Ask for Face ID to open SarvaMed',
                    trailing: NSwitch(value: on, onChanged: (v) => _setLock(v)),
                    onTap: () => _setLock(!on),
                  ),
                ),
                if (live.on(Feature.easyMode)) NRow(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(12)),
                    alignment: Alignment.center,
                    child: const T('Aa', size: 15, w: 800, color: kSapphire),
                  ),
                  title: 'Easy mode',
                  sub: 'Large text and only today’s medicines, for a parent’s phone',
                  chevron: true,
                  onTap: () => startEasyMode(context, ref),
                ),
              ]),
            ),
            FadeIn(
              delay: const Duration(milliseconds: 200),
              child: NGroup(title: 'HEALTH AND PRIVACY', [
                if (live.on(Feature.medicineCabinet)) NRow(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(12)),
                      child: const Center(child: Sv('k24a4fc', size: 18, color: kSapphire)),
                    ),
                    title: 'Medicine cabinet',
                    sub: 'Expiry reminders for medicines at home',
                    chevron: true,
                    onTap: () => go(context, 'Cabinet')),
                if (live.on(Feature.abha)) NRow(
                    icon: 'k1e95e6',
                    title: 'ABHA health ID',
                    sub: ref.watch(sampleDataProvider) ? '91-4821-7730-0012' : _abhaLine(),
                    chevron: true,
                    onTap: () {
                      profileMemberId = null;
                      go(context, 'ABHA');
                    }),
                NRow(
                    icon: 'k5152ef',
                    title: 'Privacy and data',
                    sub: 'Permissions, download or delete',
                    chevron: true,
                    onTap: () => go(context, 'Privacy')),
              ]),
            ),
            Tap(
              scale: 0.98,
              onTap: () async {
                final choice = await pickOne(context, 'Log out', const ['This device only', 'All my devices'],
                    subtitle: 'You can sign back in any time.',
                    actionSheet: true,
                    destructive: const {'This device only', 'All my devices'});
                if (choice == null || !context.mounted) return;
                await ref.read(authStateProvider).signOut(all: choice == 'All my devices');
                if (context.mounted) context.go('/login');
              },
              child: Container(
                height: 52,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: cardShadow),
                child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Sv('k7185ff', size: 18, color: kRed),
                  SizedBox(width: 8),
                  T('Log out', size: 15, w: 700, color: kRed),
                ]),
              ),
            ),
            // Long-press: switch between the live server and sample data (for testing).
            GestureDetector(
              onLongPress: !AppConfig.testerSwitch ? null : () async {
                final sample = ref.read(sampleDataProvider);
                final ok = await confirm(
                  context,
                  sample ? 'Use the live server?' : 'Use sample data?',
                  sample ? 'You’ll sign in again with your mobile number.' : 'You’ll see example data instead of your account.',
                  ok: 'Switch',
                );
                if (!ok || !context.mounted) return;
                await ref.read(authStateProvider).signOut();
                await ref.read(keyValueStoreProvider).setString(AppConfig.dataSourceKey, sample ? 'live' : 'sample');
                ref.read(sampleDataProvider.notifier).state = !sample;
                if (context.mounted) context.go('/login');
              },
              child: Column(children: [
                const Opacity(opacity: 0.55, child: BrandLogo(height: 18)),
                const SizedBox(height: 6),
                T(AppConfig.testerSwitch ? '${tr('Version')} $appVersion · ${tr(ref.watch(sampleDataProvider) ? 'Made with care in Bengaluru' : 'Live server')}' : '${tr('Version')} $appVersion',
                    size: 12, color: kMuted, align: TextAlign.center),
              ]),
            ),
          ]),
          t: 22,
        ),
      ],
    );
  }

  Widget _hero(BuildContext context) {
    final me = ref.watch(meProvider).valueOrNull;
    final orders = ref.watch(ordersProvider).valueOrNull;
    String count(ProviderListenable<AsyncValue<List<Object>>> p) => '${ref.watch(p).valueOrNull?.length ?? '–'}';
    return DarkHero(
      radius: 28,
      clip: true,
      rings: const [(-60, -40, 220, 46), (-20, 0, 140, 31)],
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          // Opened over the app from the avatar on Home, so it has a way back.
          if (ModalRoute.of(context)?.canPop ?? false) ...[
            GlassSquare('k09c17d', onTap: () => back(context)),
            const SizedBox(width: 12),
          ],
          Expanded(child: HeroTitle('Profile', trailing: GlassSquare('k7b58aa', onTap: () => go(context, 'NotifSettings')))),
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
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kPaper, kSky]),
                ),
                alignment: Alignment.center,
                child: T(me?.initials ?? '', size: 26, w: 800, color: kSapphire),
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
              T(me?.name ?? ' ', size: 22, w: 800, ls: -0.015, color: Colors.white, ellipsis: true),
              const SizedBox(height: 2),
              T(me?.prettyMobile ?? ' ', size: 14, color: kOnDark),
              const SizedBox(height: 8),
              if (ref.watch(liveConfigProvider).on(Feature.abha)) Pill('ABHA ID linked', bg: kMint16, fg: kMint, h: 26, w: 800, icon: const Sv('k4bdee8', size: 13, color: kMint)),
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        GlassStrip(radius: 18, [
          if (ref.watch(liveConfigProvider).on(Feature.family)) GlassStat(count(familyProvider), 'Family', size: 20, onTap: () => go(context, 'FamilyHub')),
          GlassStat(orders == null ? '–' : '${orders.past.length + (orders.active == null ? 0 : 1)}', 'Orders',
              size: 20, onTap: () => go(context, 'Orders')),
          if (ref.watch(liveConfigProvider).on(Feature.records)) GlassStat(count(recordsProvider), 'Records', size: 20, onTap: () => go(context, 'Records')),
        ]),
      ]),
    );
  }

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
                boxShadow: [dark ? sh(0, 14, 28, kInk22) : sh(0, 6, 18, kInk06)],
              ),
              child: Stack(clipBehavior: Clip.none, children: [
                if (dark)
                  Positioned(
                    right: -44,
                    bottom: -44,
                    child: Container(
                        width: 96, height: 96, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kTeal22))),
                  ),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: dark ? kWhite14 : kBlueTint,
                        border: dark ? Border.all(color: kWhite18) : null,
                      ),
                      child: Center(child: Sv(icon, size: 21, color: dark ? Colors.white : kSapphire)),
                    ),
                    const Spacer(),
                    Sv(dark ? 'k2f45b7' : 'k619d45', size: 18, color: dark ? Colors.white : kFaint),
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
          tile('k4d7b0e', 'Orders', _ordersLine(), 'Orders', dark: true, dot: _hasActive()),
          tile('kaa5704', 'Addresses', _addressLine(), 'Addresses'),
        ]),
      ),
      IntrinsicHeight(
        child: HStack(gap: 12, cross: CrossAxisAlignment.stretch, [
          tile('kd26d86', 'Payments', ref.watch(sampleModeProvider) ? 'GPay, HDFC card' : 'UPI, cards, cash', 'Payments'),
          tile('k03f95d', 'Help', ref.watch(liveConfigProvider).on(Feature.supportChat) ? 'Pharmacist on chat' : 'Call or message us', 'Help'),
        ]),
      ),
    ]);
  }

  bool _hasActive() => ref.watch(sampleModeProvider) || ref.watch(ordersProvider).valueOrNull?.active != null;

  String _ordersLine() {
    if (ref.watch(sampleModeProvider)) return '1 on the way';
    final a = ref.watch(ordersProvider).valueOrNull?.active;
    if (a == null) return 'Your orders';
    return a.status == 'out_for_delivery' ? '1 on the way' : '1 in progress';
  }

  String _addressLine() {
    if (ref.watch(sampleModeProvider)) return '3 saved';
    final n = ref.watch(addressesProvider).valueOrNull?.length;
    return n == null ? 'Where we deliver' : (n == 0 ? 'Add an address' : '$n saved');
  }

  Widget _saved(BuildContext context) => Tap(
        scale: 0.98,
        onTap: () => go(context, 'Orders'),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kIceSoft, kSky]),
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
