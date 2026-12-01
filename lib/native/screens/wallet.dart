import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../dc/dc_bindings.dart' show dcUseWallet;
import '../data/format.dart';
import '../data/wallet.dart';
import '../kit/kit.dart';
import '../nav.dart';

const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// The SarvaMed wallet card with a 3D tilt you can drag.
class WalletCard extends StatefulWidget {
  const WalletCard({super.key, required this.balance});
  final String balance;

  @override
  State<WalletCard> createState() => _WalletCardState();
}

class _WalletCardState extends State<WalletCard> with TickerProviderStateMixin {
  Offset _tilt = Offset.zero;
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 800), value: motionOff ? 1 : 0);
  late final AnimationController _sheen = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));

  @override
  void initState() {
    super.initState();
    if (!motionOff) {
      _in.forward();
      _sheen.repeat();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _sheen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 236,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
          left: 22,
          right: 22,
          top: 22,
          height: 214,
          child: Transform.translate(
            offset: const Offset(0, -14),
            child: Transform.rotate(
              angle: -4 * 3.14159 / 180,
              child: Opacity(
                opacity: 0.9,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: const LinearGradient(begin: Alignment(-0.6, -1), end: Alignment(0.6, 1), colors: [Color(0xFFD5E3E2), Color(0xFF8FB1AF)]),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 14,
          height: 214,
          child: GestureDetector(
            onPanUpdate: (d) => setState(() => _tilt = Offset((_tilt.dx + d.delta.dx / 300).clamp(-0.25, 0.25), (_tilt.dy + d.delta.dy / 300).clamp(-0.25, 0.25))),
            onPanEnd: (_) => setState(() => _tilt = Offset.zero),
            child: AnimatedBuilder(
              animation: _in,
              builder: (_, child) {
                final v = Curves.easeOutBack.transform(_in.value);
                return Transform(
                  alignment: Alignment.bottomCenter,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0011)
                    ..rotateX(-_tilt.dy + (1 - v) * 0.5)
                    ..rotateY(_tilt.dx)
                    ..translate(0.0, (1 - v) * 30),
                  child: Opacity(opacity: _in.value.clamp(0, 1), child: child),
                );
              },
              child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: const LinearGradient(
                      begin: Alignment(-0.7, -1),
                      end: Alignment(0.7, 1),
                      colors: [Color(0xFF24508C), kSapphire, Color(0xFF10243E)],
                      stops: [0, 0.45, 1],
                    ),
                    boxShadow: [sh(0, 26, 50, const Color(0x5910243E))],
                  ),
                  child: Stack(children: [
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(center: Alignment(1, -1), radius: 1.3, colors: [Color(0xFF3A6CB0), Color(0x003A6CB0)], stops: [0, 0.55]),
                        ),
                      ),
                    ),
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(center: Alignment(-1, 1), radius: 1.1, colors: [Color(0xFF0B1A2E), Color(0x000B1A2E)], stops: [0, 0.6]),
                        ),
                      ),
                    ),
                    const Positioned.fill(child: Sv('kf95a7c', w: 350, h: 214)),
                    AnimatedBuilder(
                      animation: _sheen,
                      builder: (_, __) => Positioned(
                        top: -90,
                        bottom: -90,
                        left: -220 + 640 * _sheen.value,
                        width: 160,
                        child: Transform.rotate(
                          angle: 0.35,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0x00FFFFFF), Color(0x29FFFFFF), Color(0x00FFFFFF)])),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Row(children: [
                          T('सर्व', size: 19, w: 800, color: Colors.white, deva: true),
                          T('Med', size: 17, w: 800, ls: -0.02, color: Colors.white),
                          SizedBox(width: 8),
                          T('WALLET', size: 11, w: 800, ls: 0.18, color: Color(0xFFB4CCCB)),
                          Spacer(),
                          Sv('k06961b', w: 38, h: 30),
                        ]),
                        const Spacer(),
                        const T('Total balance', size: 12, color: Color(0xFFC9D6EA)),
                        T(widget.balance, size: 46, w: 800, lh: 1.05, ls: -0.04, color: Colors.white),
                        const SizedBox(height: 12),
                        Row(children: [
                          const T('ANANYA SHARMA', size: 13, w: 700, ls: 0.04, color: Colors.white),
                          const Spacer(),
                          Pill(dcUseWallet ? 'Auto-pay on' : 'Auto-pay off', bg: const Color(0x297FD3A8), fg: const Color(0xFF9BE3BE), h: 26, w: 800),
                        ]),
                      ]),
                    ),
                  ]),
                ),
            ),
          ),
        ),
      ]),
    );
  }
}

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  String _filter = 'All';

  bool _match(WalletTx t) => switch (_filter) {
        'Added' => t.reason == 'adjustment' || t.reason == 'topup',
        'Rewards' => t.reason == 'cashback' || t.reason == 'referral',
        'Spent' => !t.credit,
        'Refunds' => t.reason == 'refund',
        _ => true,
      };

  (Color, Color, String) _style(WalletTx t) {
    if (t.reason == 'refund') return (const Color(0xFFFDF1E4), const Color(0xFF995800), 'k57d4c8');
    if (t.reason == 'adjustment' || t.reason == 'topup') return (const Color(0xFFE8F1F0), kSapphire, 'kb5387b');
    if (!t.credit) return (const Color(0xFFEEF3FA), kSapphire, 'ke5061a');
    return (const Color(0xFFE3F1EA), const Color(0xFF1E6B45), 'k68a805');
  }

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(walletProvider).valueOrNull ?? WalletView.sample;
    final card = [sh(0, 6, 18, const Color(0x0F10243E))];
    final txs = w.txs.where(_match).toList();
    final groups = <String, List<WalletTx>>{};
    for (final t in txs) {
      groups.putIfAbsent('${_months[t.at.month - 1].toUpperCase()} ${t.at.year}', () => []).add(t);
    }
    final cashShare = w.balance <= 0 ? 0.5 : (w.cash / w.balance).clamp(0.08, 0.92);

    Widget action(String icon, String label, VoidCallback onTap) => Expanded(
          child: Tap(
            scale: 0.92,
            onTap: onTap,
            child: Column(children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: kLine),
                  boxShadow: [sh(0, 8, 20, const Color(0x1410243E))],
                ),
                child: Center(child: Sv(icon, size: 22, color: kSapphire)),
              ),
              const SizedBox(height: 8),
              T(label, size: 13, w: 700),
            ]),
          ),
        );

    Widget bar(String m, String v, double h, {bool hi = false}) => Expanded(
          child: Column(children: [
            T(v, size: 11, w: 800, color: hi ? kSapphire : kMuted),
            const SizedBox(height: 6),
            SizedBox(
              height: 84,
              width: 34,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: motionOff ? h : 0, end: h),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, __) => Container(
                    height: v,
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(10), bottom: Radius.circular(6)),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: hi ? const [Color(0xFF2C5A97), kSapphire] : const [Color(0xFFD5E3E2), Color(0xFFB4CCCB)],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            T(m, size: 12, color: kSub),
          ]),
        );

    return NScreen(
      headerHeight: 80,
      onRefresh: () => ref.refresh(walletProvider.future),
      background: const _TopGlow(),
      header: TopBar(title: 'Wallet', titleSize: 20, actions: [IconSquare('k68cde8', onTap: () => go(context, 'Help'))]),
      slivers: [
        box(WalletCard(balance: rupees(w.balance)), t: 2),
        box(
          VStack(gap: 20, [
            Card2(
              shadow: card,
              child: Column(children: [
                SizedBox(
                  height: 12,
                  child: Row(children: [
                    Expanded(
                      flex: (cashShare * 1000).round(),
                      child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), gradient: const LinearGradient(colors: [Color(0xFF24508C), kSapphire]))),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      flex: ((1 - cashShare) * 1000).round(),
                      child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), gradient: const LinearGradient(colors: [Color(0xFFD5E3E2), Color(0xFF8FB1AF)]))),
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: _split(kSapphire, 'Cash', rupees(w.cash), const T('Never expires', size: 12, color: kSub))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _split(
                      const Color(0xFF8FB1AF),
                      'Rewards',
                      rupees(w.rewards),
                      const Row(children: [
                        Sv('k7a6e82', size: 12, color: Color(0xFF995800)),
                        SizedBox(width: 4),
                        T('₹48 expires 22 Feb', size: 12, w: 700, color: Color(0xFF995800)),
                      ]),
                    ),
                  ),
                ]),
              ]),
            ),
            Row(children: [
              action('kb077bd', 'Add money', () => go(context, 'WalletAdd')),
              action('kb2f850', 'Earn ₹100', () => go(context, 'Referral')),
              action('kdcb30b', 'Statement', () => toast(context, 'Statement saved to Files')),
              action('k0e4a60', 'Pay with', () => go(context, 'Payments')),
            ]),
            Card2(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              shadow: card,
              child: HStack(gap: 12, [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(12)),
                  child: const Center(child: Sv('k4d7b0e', size: 19, color: kSapphire)),
                ),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const T('Use wallet at checkout', size: 15, w: 700),
                    T(dcUseWallet ? 'On. Up to ${rupees(w.balance)} comes off your next order' : 'Off. Your wallet stays untouched', size: 13, lh: 1.4, color: kSub),
                  ]),
                ),
                NSwitch(
                  value: dcUseWallet,
                  onChanged: (v) {
                    setState(() => dcUseWallet = v);
                    toast(context, v ? 'Wallet will be used at checkout' : 'Wallet won’t be used at checkout');
                  },
                ),
              ]),
            ),
            Card2(
              padding: const EdgeInsets.all(18),
              shadow: card,
              child: Column(children: [
                const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('Saved with your wallet', size: 13, color: kSub),
                      T('₹652', size: 28, w: 800, ls: -0.03),
                      T('since August', size: 13, color: kSub),
                    ]),
                  ),
                  Pill('Best month', bg: Color(0xFFE3F1EA), fg: Color(0xFF1E6B45), h: 28, w: 800, icon: Sv('kb37640', size: 13, color: Color(0xFF1E6B45))),
                ]),
                const SizedBox(height: 14),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  bar('Aug', '₹64', 20),
                  const SizedBox(width: 14),
                  bar('Sep', '₹92', 29),
                  const SizedBox(width: 14),
                  bar('Oct', '₹228', 71),
                  const SizedBox(width: 14),
                  bar('Nov', '₹268', 84, hi: true),
                ]),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  const T('History', size: 18, w: 800),
                  const Spacer(),
                  T('${w.txs.length} entries', size: 13, color: kSub),
                ]),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                physics: const BouncingScrollPhysics(),
                child: Row(children: [
                  for (final f in const ['All', 'Added', 'Rewards', 'Spent', 'Refunds']) ...[
                    Choice(f, selected: _filter == f, onTap: () => setState(() => _filter = f)),
                    const SizedBox(width: 8),
                  ],
                ]),
              ),
            ]),
            AnimatedSize(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: groups.isEmpty
                  ? const Padding(padding: EdgeInsets.symmetric(vertical: 30), child: T('Nothing here yet', size: 14, color: kSub, align: TextAlign.center))
                  : VStack(gap: 20, [
                      for (final g in groups.entries) _month(g.key, g.value, card),
                    ]),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Sv('k9c482a', size: 15, color: kSub),
                SizedBox(width: 8),
                Expanded(child: T('Rewards can pay up to 20% of an order and expire 90 days after you get them. Cash never expires.', size: 12, lh: 1.5, color: kSub)),
              ]),
            ),
          ]),
          t: 18,
          b: 40,
        ),
      ],
    );
  }

  Widget _split(Color dot, String label, String value, Widget sub) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(margin: const EdgeInsets.only(top: 5), width: 10, height: 10, decoration: BoxDecoration(color: dot, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(label, size: 13, color: kSub),
            T(value, size: 20, w: 800, ls: -0.02),
            sub,
          ]),
        ),
      ]);

  Widget _month(String title, List<WalletTx> list, List<BoxShadow> card) {
    final net = list.fold<double>(0, (a, t) => a + (t.credit ? t.amount : -t.amount));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 0, 2, 4),
        child: Row(children: [
          T(title, size: 12, w: 800, ls: 0.12, color: kSub),
          const Spacer(),
          T('${net >= 0 ? '+' : '−'} ${rupees(net.abs())}', size: 12, w: 700, color: kSub),
        ]),
      ),
      Card2(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        shadow: card,
        child: Stack(children: [
          Positioned(left: 20, top: 26, bottom: 26, child: Container(width: 2, color: kLine)),
          Column(children: [
            for (final t in list)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: _style(t).$1, boxShadow: [sh(0, 0, 0, kBg, spread: 4)]),
                    child: Center(child: Sv(_style(t).$3, size: 18, color: _style(t).$2)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T(t.title, size: 15, w: 700),
                      T('${t.sub.isEmpty ? '' : '${t.sub} · '}${t.at.day} ${_mon[t.at.month - 1]}', size: 13, color: kSub, maxLines: 1, ellipsis: true),
                    ]),
                  ),
                  T('${t.credit ? '+' : '−'} ${rupees(t.amount)}', size: 15, w: 800, color: t.credit ? const Color(0xFF1E6B45) : kInk),
                ]),
              ),
          ]),
        ]),
      ),
    ]);
  }
}

class _TopGlow extends StatelessWidget {
  const _TopGlow();
  @override
  Widget build(BuildContext context) => const Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
        height: 480,
        child: Stack(children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(-0.6, -1), radius: 0.9, colors: [Color(0xFFDCEAE9), Color(0x00DCEAE9)], stops: [0, 0.7])),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(1, -0.8), radius: 0.8, colors: [Color(0xFFDCE6F5), Color(0x00DCE6F5)], stops: [0, 0.7])),
            ),
          ),
        ]),
      ),
      );
}

