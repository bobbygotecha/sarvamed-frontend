import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/live_config.dart';
import '../../core/providers.dart';
import '../data/catalog.dart';
import '../data/family.dart';

import 'swara_sheet.dart';
import '../kit/actions.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';

/// Everything on this page, for the share sheet.
const _medShareText = '''Telmisartan 40 mg Tablet
Brand: Telma 40 · Glenmark Pharmaceuticals
Prescription required. In stock at SarvaMed.

Price
• 15 tablets: ₹142 (MRP ₹168, 15% off)
• 30 tablets: ₹270 (MRP ₹336, 20% off)

Cheaper alternative: Telmisartan 40 by Cipla, ₹64
Sold by SarvaMed Pharmacy, Koramangala

What it’s for
Telmisartan lowers high blood pressure by relaxing blood vessels. It also lowers the risk of heart attack and stroke.

How to take it
Take once a day at the same time, with or without food. Don’t stop suddenly without asking your doctor.

Side effects
Dizziness, back pain or a blocked nose. Tell your doctor if you feel faint or notice swelling.

Add a valid prescription and a pharmacist will check it before dispatch.
Shared from SarvaMed. Take medicines only as your doctor advises.''';

class MedDetailScreen extends ConsumerStatefulWidget {
  const MedDetailScreen({super.key});

  @override
  ConsumerState<MedDetailScreen> createState() => _MedDetailScreenState();
}

class _MedDetailScreenState extends ConsumerState<MedDetailScreen> {
  int _pack = 0;
  bool _adding = false;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context).bottom;
    final live = ref.watch(medDetailProvider);
    if (ref.watch(selectedMedProvider) != null) {
      final d = live.valueOrNull;
      if (d != null) return _live(context, d, pad);
      return NScreen(
        headerHeight: 84,
        header: const TopBar(title: 'Medicine', titleSize: 19),
        slivers: [
          box(
            live.hasError
                ? const SwaraEmpty('Couldn’t load this medicine', body: 'Check your connection and try again.')
                : const SkeletonCard(),
            t: 20,
          ),
        ],
      );
    }
    if (!ref.watch(sampleModeProvider)) {
      // Opened without picking a medicine: nothing to show, so no stand-in.
      return NScreen(
        headerHeight: 84,
        header: const TopBar(title: 'Medicine', titleSize: 19),
        slivers: [
          box(
            VStack(gap: 14, [
              const SwaraEmpty('No medicine selected', body: 'Search for a medicine to see its details.'),
              PrimaryButton('Search medicines', height: 48, onTap: () => openMedicineSearch(context)),
            ]),
            t: 20,
          ),
        ],
      );
    }
    return Stack(children: [
      NScreen(
        underStatusBar: true,
        bottom: Container(
          padding: EdgeInsets.fromLTRB(20, 14, 20, pad > 0 ? pad : 22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            boxShadow: [sh(0, -10, 30, kInk08)],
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
                  Pill('Rx', bg: kAmberTint, fg: kAmber, w: 800, padX: 9),
                  SizedBox(width: 8),
                  Pill('In stock', bg: kGreenTint, fg: kGreen, w: 800, padX: 9),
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
                  T(_pack == 0 ? '15% off' : '20% off', size: 14, w: 800, color: kGreen),
                ]),
              ]),
              HStack(gap: 10, [_packCard(0, '15 tablets', '₹142'), _packCard(1, '30 tablets', '₹270')]),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: kAmberSoft,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: kAmberLine),
                ),
                child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Sv('k464199', size: 20),
                  SizedBox(width: 12),
                  Expanded(
                    child: Rt([
                      R('Prescription required. ', w: 700, color: kInk),
                      R('Add a valid prescription and a pharmacist will check it before dispatch.'),
                    ], size: 13, lh: 1.5, color: kInk2),
                  ),
                ]),
              ),
              _link(context, 'kcc6638', null, 'Same salt, lower price', 'Telmisartan 40 by Cipla · ₹64', 'Search', subGreen: true),
              _link(context, 'k5152ef', 'Sold and dispatched by', 'SarvaMed Pharmacy, Koramangala', null, null),
              const Expand(
                title: 'About this medicine',
                child: T(
                    'Telmisartan lowers high blood pressure by relaxing blood vessels. It also lowers the risk of heart attack and stroke.',
                    size: 14,
                    lh: 1.55,
                    color: kInk2),
              ),
              const Expand(
                title: 'How to take it',
                child: T('Take once a day at the same time, with or without food. Don’t stop suddenly without asking your doctor.',
                    size: 14, lh: 1.55, color: kInk2),
              ),
              const Expand(
                title: 'Side effects',
                child: T('Dizziness, back pain or a blocked nose. Tell your doctor if you feel faint or notice swelling.',
                    size: 14, lh: 1.55, color: kInk2),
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

  /// The page for a medicine from the API.
  Widget _live(BuildContext context, MedDetail d, double pad) {
    final m = d.med;
    final off = m.mrp == null ? 0 : ((m.mrp! - m.price) / m.mrp! * 100).round();
    final share = [
      m.name,
      [m.brand, m.maker].where((e) => e.isNotEmpty).join(' · '),
      if (m.rx) 'Prescription required.',
      '${m.pack}: ₹${m.price}${m.mrp != null ? ' (MRP ₹${m.mrp}, $off% off)' : ''}',
      if (d.uses.isNotEmpty) '\nWhat it’s for\n${d.uses.join(', ')}',
      if (d.howToUse != null) '\nHow to take it\n${d.howToUse}',
      if (d.sideEffects.isNotEmpty) '\nSide effects\n${d.sideEffects.join(', ')}',
      '\nShared from SarvaMed. Take medicines only as your doctor advises.',
    ].join('\n');
    Future<void> addToCart() async {
      if (_adding) return;
      setState(() => _adding = true);
      try {
        await ref.read(apiClientProvider).send('PUT', '/cart/items/${m.id}', body: const {'qty': 1});
        if (context.mounted) go(context, 'RxCart');
      } catch (_) {
        if (context.mounted) toast(context, 'Couldn’t add to cart. Try again.');
      } finally {
        if (mounted) setState(() => _adding = false);
      }
    }

    return Stack(children: [
      NScreen(
        underStatusBar: true,
        bottom: Container(
          padding: EdgeInsets.fromLTRB(20, 14, 20, pad > 0 ? pad : 22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            boxShadow: [sh(0, -10, 30, kInk08)],
          ),
          child: m.rx
              ? PrimaryButton('Add with prescription',
                  icon: const Sv('kdd8c7f', size: 19, color: Colors.white), onTap: () => go(context, 'RxUpload'))
              : PrimaryButton('Add to cart', icon: const Sv('ke5061a', size: 19, color: Colors.white), enabled: d.inStock, loading: _adding, onTap: addToCart),
        ),
        slivers: [
          SliverToBoxAdapter(child: _hero(context, share: share)),
          box(
            VStack(gap: 16, [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  if (m.rx) ...[const Pill('Rx', bg: kAmberTint, fg: kAmber, w: 800, padX: 9), const SizedBox(width: 8)],
                  d.inStock
                      ? const Pill('In stock', bg: kGreenTint, fg: kGreen, w: 800, padX: 9)
                      : const Pill('Out of stock', bg: kRedTint, fg: kRed, w: 800, padX: 9),
                ]),
                const SizedBox(height: 10),
                T(m.name, size: 24, w: 800, ls: -0.02, lh: 1.2),
                const SizedBox(height: 4),
                T([m.brand, m.maker].where((e) => e.isNotEmpty).join(' · '), size: 14, color: kSub),
                const SizedBox(height: 12),
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  T('₹${m.price}', size: 26, w: 800),
                  if (m.mrp != null) ...[
                    const SizedBox(width: 8),
                    T('₹${m.mrp}', size: 14, color: kMuted, decoration: TextDecoration.lineThrough),
                    const SizedBox(width: 8),
                    T('$off% off', size: 14, w: 800, color: kGreen),
                  ],
                ]),
                if (m.pack.isNotEmpty) T(m.pack, size: 13, color: kSub),
              ]),
              if (m.rx)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: kAmberSoft,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: kAmberLine),
                  ),
                  child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Sv('k464199', size: 20),
                    SizedBox(width: 12),
                    Expanded(
                      child: Rt([
                        R('Prescription required. ', w: 700, color: kInk),
                        R('Add a valid prescription and a pharmacist will check it before dispatch.'),
                      ], size: 13, lh: 1.5, color: kInk2),
                    ),
                  ]),
                ),
              if (d.uses.isNotEmpty)
                Expand(title: 'About this medicine', child: T(d.uses.join(', '), size: 14, lh: 1.55, color: kInk2)),
              if (d.howToUse != null) Expand(title: 'How to take it', child: T(d.howToUse!, size: 14, lh: 1.55, color: kInk2)),
              if (d.sideEffects.isNotEmpty)
                Expand(title: 'Side effects', child: T(d.sideEffects.join(', '), size: 14, lh: 1.55, color: kInk2)),
              if (d.warnings.isNotEmpty) Expand(title: 'Warnings', child: T(d.warnings.join('\n'), size: 14, lh: 1.55, color: kInk2)),
            ]),
            t: 20,
          ),
        ],
      ),
      if (ref.watch(liveConfigProvider).on(Feature.swara))
        Positioned(
          right: 16,
          bottom: (pad > 0 ? pad : 22) + 14 + 56 + 16,
          child: SwaraPill('Ask about this',
              onTap: () => showSwaraSheet(context, firstName: (ref.read(meProvider).valueOrNull?.name ?? '').split(' ').first)),
        ),
    ]);
  }

  Widget _hero(BuildContext context, {String share = _medShareText}) {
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
            Builder(builder: (c) => IconSquare('k74686c', header: true, onTap: () => shareText(c, share))),
            const SizedBox(width: 10),
            IconSquare('ke5061a', header: true, onTap: () => go(context, 'RxCart')),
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
              border: Border.all(color: _pack == i ? kSapphire : kBorder, width: 1.5),
              boxShadow: _pack == i ? [sh(0, 8, 18, kSapphire12)] : null,
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(title, size: 14, w: 700),
              T(price, size: 13, color: kSub),
            ]),
          ),
        ),
      );

  Widget _link(BuildContext context, String icon, String? kicker, String title, String? sub, String? to, {bool subGreen = false}) => Tap(
        scale: 0.98,
        onTap: to == null ? null : () => go(context, to),
        child: Card2(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: HStack(gap: 12, [
            IconTile(icon, tone: Tone.green),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (kicker != null) T(kicker, size: 13, color: kSub),
                T(title, size: 15, w: 700),
                if (sub != null) T(sub, size: 13, w: subGreen ? 600 : 400, color: subGreen ? kGreen : kSub),
              ]),
            ),
            if (to != null) const Sv('k619d45', size: 18, color: kFaint),
          ]),
        ),
      );
}
