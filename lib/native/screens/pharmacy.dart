import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/providers.dart';
import '../data/session.dart';
import '../kit/actions.dart';
import '../kit/kit.dart';
import '../nav.dart';

/// The store handling your latest order (`store` on the order), if any.
final orderStoreProvider = FutureProvider.autoDispose<Map<String, dynamic>?>((ref) async {
  final api = ref.read(apiClientProvider);
  final ids = <String>[
    if (lastOrderId != null) lastOrderId!,
    for (final o in await api.getItems('/orders', query: const {'pageSize': 5})) '${o['publicId']}',
  ];
  for (final id in ids.toSet()) {
    final store = (await api.getMap('/orders/$id'))['store'];
    if (store is Map && '${store['name'] ?? ''}'.isNotEmpty) return Map<String, dynamic>.from(store);
  }
  return null;
});

class PharmacyScreen extends ConsumerWidget {
  const PharmacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(sampleModeProvider)) return const _PharmacyLive();
    final top = MediaQuery.paddingOf(context).top;
    const card = cardShadow;
    Widget stat(Widget v, String s) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(color: kBg, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [v, T(s, size: 11, color: kSub)]),
          ),
        );
    Widget person(String i, String n, String s, String y, {bool line = true}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: line ? const Border(top: BorderSide(color: kLine)) : null),
          child: Row(children: [
            Initials(i,
                size: 42,
                fontSize: 13,
                fg: Colors.white,
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kAzure, kSapphire])),
            const SizedBox(width: 12),
            Expanded(
                child:
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [T(n, size: 15, w: 700), T(s, size: 12, color: kSub)])),
            T(y, size: 12, w: 700, color: kSub),
          ]),
        );
    Widget promise(String icon, String t, String s, {bool line = true}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: line ? const Border(top: BorderSide(color: kLine)) : null),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconTile(icon, tone: Tone.green),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [T(t, size: 15, w: 700), T(s, size: 13, lh: 1.45, color: kSub)])),
          ]),
        );
    Widget lic(String a, String b, {bool line = true}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(border: line ? const Border(top: BorderSide(color: kLine)) : null),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(a, size: 13, color: kSub),
            const SizedBox(width: 16),
            Expanded(child: T(b, size: 13, w: 700, align: TextAlign.right)),
          ]),
        );
    Widget hours(String a, String b) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [T(a, size: 14, color: kBody), const Spacer(), T(b, size: 14, w: 700)]),
        );
    Widget sq(String icon, VoidCallback onTap) => Tap(
          scale: 0.92,
          label: iconLabel(icon),
          onTap: onTap,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: floatShadow),
            child: Center(child: Sv(icon, size: 20, color: kInk)),
          ),
        );
    return NScreen(
      underStatusBar: true,
      slivers: [
        SliverToBoxAdapter(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              height: 230 + top,
              child: Stack(clipBehavior: Clip.hardEdge, children: [
                Positioned.fill(child: Container(color: kBorderSoft)),
                Positioned(
                  left: -40,
                  top: top - 40,
                  child: const Sv('kccd41a', w: 390, h: 470),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: top + 150 - 56,
                  child: Column(children: [
                    Container(
                      height: 32,
                      padding: const EdgeInsets.fromLTRB(6, 0, 12, 0),
                      decoration:
                          BoxDecoration(color: kSapphire, borderRadius: BorderRadius.circular(999), boxShadow: [sh(0, 8, 18, kSapphire35)]),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        CircleAvatar(radius: 11, backgroundColor: kWhite18, child: Sv('k898c00', size: 12, color: Colors.white)),
                        SizedBox(width: 6),
                        T('SarvaMed Pharmacy', size: 13, w: 700, color: Colors.white),
                      ]),
                    ),
                    Container(width: 2, height: 10, color: kSapphire),
                    Container(
                        width: 14,
                        height: 14,
                        decoration:
                            BoxDecoration(shape: BoxShape.circle, color: kSapphire, border: Border.all(color: Colors.white, width: 3))),
                  ]),
                ),
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 60,
                  child: DecoratedBox(
                      decoration: BoxDecoration(
                          gradient:
                              LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00F3F6FA), kBg]))),
                ),
                Positioned(
                  top: top + 18,
                  left: 20,
                  right: 20,
                  child: Row(children: [
                    sq('k09c17d', () => back(context)),
                    const Spacer(),
                    Builder(
                        builder: (c) => sq(
                            'k74686c',
                            () => shareText(
                                c, 'SarvaMed Pharmacy, 80 Feet Rd, 6th Block, Koramangala, Bengaluru 560034 · +91 80 4123 4567'))),
                  ]),
                ),
              ]),
            ),
            Transform.translate(
              offset: const Offset(0, -40),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: VStack(gap: 16, [
                  Card2(
                    padding: const EdgeInsets.all(20),
                    shadow: card,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Wrap(spacing: 8, runSpacing: 8, children: [
                        Pill('Licensed pharmacy', bg: kGreenTint, fg: kGreen, w: 800, padX: 9),
                        Pill('Open now', w: 800, padX: 9),
                      ]),
                      const SizedBox(height: 10),
                      const T('SarvaMed Pharmacy, Koramangala', size: 23, w: 800, lh: 1.2, ls: -0.02),
                      const SizedBox(height: 6),
                      const T('80 Feet Rd, 6th Block, Koramangala, Bengaluru 560034', size: 14, lh: 1.5, color: kBody),
                      const SizedBox(height: 14),
                      Row(children: [
                        stat(
                            const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [Sv('k5f2444', size: 15, color: kStar), SizedBox(width: 4), T('4.8', size: 16, w: 800)]),
                            '12,400 ratings'),
                        const SizedBox(width: 8),
                        stat(const T('1.2 km', size: 16, w: 800), 'from Home'),
                        const SizedBox(width: 8),
                        stat(const T('Since 2019', size: 16, w: 800), 'serving you'),
                      ]),
                      const SizedBox(height: 14),
                      Row(children: [
                        Expanded(
                            child: SecondaryButton('Call',
                                height: 46, icon: const Sv('k9cd021', size: 17, color: kSapphire), onTap: () => call('+918041234567'))),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SecondaryButton(
                            'Directions',
                            height: 46,
                            icon: const Sv('k052533', size: 17, color: kSapphire),
                            onTap: () async {
                              try {
                                await launchUrl(Uri.parse('https://maps.apple.com/?q=SarvaMed+Pharmacy+Koramangala+Bengaluru'),
                                    mode: LaunchMode.externalApplication);
                              } catch (_) {}
                            },
                          ),
                        ),
                      ]),
                    ]),
                  ),
                  Expand(
                    title: 'Open now',
                    headerHeight: 64,
                    header: Row(children: [
                      IconTile('kbe03b3'),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          T('Open now · closes 11 PM', size: 15, w: 700),
                          T('Delivery 7 AM to 11 PM', size: 13, color: kSub),
                        ]),
                      ),
                    ]),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 52),
                      child: Column(children: [
                        hours('Monday to Saturday', '7:00 AM – 11:00 PM'),
                        hours('Sunday', '8:00 AM – 10:00 PM'),
                        hours('Emergency line', '24 hours'),
                      ]),
                    ),
                  ),
                  Card2(
                    shadow: card,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const Padding(padding: EdgeInsets.only(bottom: 4), child: T('Our pharmacists', size: 16, w: 800)),
                      person('PN', 'Priya N., B.Pharm', 'Pharmacist in charge · KSPC 30418', '8 years', line: false),
                      person('AK', 'Arun K., M.Pharm', 'Pharmacist · KSPC 27760', '11 years'),
                      person('SR', 'Sneha R., B.Pharm', 'Pharmacist · KSPC 33102', '4 years'),
                    ]),
                  ),
                  Card2(
                    shadow: card,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const Padding(padding: EdgeInsets.only(bottom: 4), child: T('Our promise', size: 16, w: 800)),
                      promise('k5152ef', 'Genuine medicines', 'Bought only from licensed distributors, with batch tracking', line: false),
                      promise('k5fe844', 'Cold-chain storage', 'Insulin and vaccines kept at 2–8°C until they reach you'),
                      promise('kf6efbc', 'Every prescription checked', 'By a registered pharmacist before anything is packed'),
                      promise('k46a690', 'Easy returns', 'Unopened, wrongly delivered or damaged items, within 7 days'),
                    ]),
                  ),
                  Card2(
                    shadow: card,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const Row(children: [
                        Sv('k186448', size: 20, color: kSapphire),
                        SizedBox(width: 10),
                        T('Licences and registration', size: 16, w: 800)
                      ]),
                      const SizedBox(height: 6),
                      lic('Drug licence', 'KA-B21-215554, KA-B21-215555 (Form 20B / 21B)', line: false),
                      lic('GSTIN', '29ABCDS1234F1Z5'),
                      lic('FSSAI', '11225999000123'),
                      lic('Licence valid until', '31 March 2029'),
                      const SizedBox(height: 10),
                      const T('Issued by the Karnataka State Drugs Control Department. Registered under the Drugs and Cosmetics Act, 1940.',
                          size: 12, lh: 1.5, color: kSub),
                    ]),
                  ),
                ]),
              ),
            ),
          ]),
        ),
      ],
    );
  }
}

/// The live page: the store from your order, and what every SarvaMed partner
/// pharmacy promises. Nothing here is made up.
class _PharmacyLive extends ConsumerWidget {
  const _PharmacyLive();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(orderStoreProvider);
    final s = store.valueOrNull;
    final name = '${s?['name'] ?? ''}';
    final mobile = '${s?['mobile'] ?? ''}';
    final licence = '${s?['licenceNo'] ?? ''}';
    final loc = s?['locationDetails'];
    final address = loc is Map ? [loc['addressLine'], loc['area'], loc['city'], loc['pincode']].where((e) => e != null && '$e'.isNotEmpty).join(', ') : '';
    Widget promise(String icon, String t, String sub, {bool line = true}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: line ? const Border(top: BorderSide(color: kLine)) : null),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconTile(icon, tone: Tone.green),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [T(t, size: 15, w: 700), T(sub, size: 13, lh: 1.45, color: kSub)])),
          ]),
        );
    return NScreen(
      headerHeight: 80,
      header: const TopBar(title: 'Our pharmacy', titleSize: 19),
      onRefresh: () async {
        ref.invalidate(orderStoreProvider);
        await ref.read(orderStoreProvider.future).catchError((_) => null);
      },
      slivers: [
        box(
          VStack(gap: 16, [
            if (store.isLoading && s == null)
              const SkeletonCard(lines: 3)
            else
              Card2(
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Pill('Licensed pharmacy', bg: kGreenTint, fg: kGreen, w: 800, padX: 9),
                  const SizedBox(height: 10),
                  T(name.isEmpty ? 'SarvaMed partner pharmacies' : name, size: 23, w: 800, lh: 1.2, ls: -0.02),
                  const SizedBox(height: 6),
                  T(
                      name.isEmpty
                          ? 'A licensed store near your address packs each order. Its name and number show here once it accepts your order.'
                          : (address.isEmpty ? 'Packing your latest order' : address),
                      size: 14,
                      lh: 1.5,
                      color: kBody),
                  if (licence.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Rt([const R('Drug licence '), R(licence, w: 700, color: kInk)], size: 13, color: kSub),
                  ],
                  if (mobile.isNotEmpty || name.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Row(children: [
                      if (mobile.isNotEmpty)
                        Expanded(
                            child: SecondaryButton('Call',
                                height: 46, icon: const Sv('k9cd021', size: 17, color: kSapphire), onTap: () => call(mobile))),
                      if (mobile.isNotEmpty && name.isNotEmpty) const SizedBox(width: 10),
                      if (name.isNotEmpty)
                        Expanded(
                          child: SecondaryButton(
                            'Directions',
                            height: 46,
                            icon: const Sv('k052533', size: 17, color: kSapphire),
                            onTap: () async {
                              try {
                                await launchUrl(
                                    Uri.parse('https://maps.apple.com/?q=${Uri.encodeQueryComponent([name, address].where((e) => e.isNotEmpty).join(', '))}'),
                                    mode: LaunchMode.externalApplication);
                              } catch (_) {}
                            },
                          ),
                        ),
                    ]),
                  ],
                ]),
              ),
            Card2(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(padding: EdgeInsets.only(bottom: 4), child: T('Our promise', size: 16, w: 800)),
                promise('k5152ef', 'Genuine medicines', 'Bought only from licensed distributors, with batch tracking', line: false),
                promise('k5fe844', 'Cold-chain storage', 'Insulin and vaccines kept at 2–8°C until they reach you'),
                promise('kf6efbc', 'Every prescription checked', 'By a registered pharmacist before anything is packed'),
                promise('k46a690', 'Easy returns', 'Unopened, wrongly delivered or damaged items, within 7 days'),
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
