import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/live_config.dart';
import '../../core/providers.dart';
import 'swara_sheet.dart';
import '../data/family.dart';
import '../data/order.dart';
import '../data/payments.dart';
import '../data/session.dart';
import '../kit/actions.dart';
import '../kit/kit.dart';
import '../kit/rx_paper.dart';
import '../kit/scenes.dart';
import '../nav.dart';

/// The photo came out blurry.
class RxBlurryScreen extends StatelessWidget {
  const RxBlurryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    Widget reason(String tag, String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: kAmberSoft, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            SizedBox(width: 74, child: T(tag, size: 14, w: 700, color: kAmber)),
            const SizedBox(width: 12),
            Expanded(child: T(text, size: 14, color: kInk2)),
          ]),
        );
    return scene(dark: true, bg: kCamera, children: [
      Positioned(
        top: top + 84,
        left: 0,
        right: 0,
        child: Center(
          child: Transform.rotate(
            angle: -6 * 3.14159 / 180,
            child: Container(
              width: 250,
              height: 290,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
              child: Stack(children: [
                Positioned(
                  top: -46,
                  left: 0,
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 2.6, sigmaY: 2.6),
                    child: ColorFiltered(
                      colorFilter: const ColorFilter.matrix([
                        0.68, 0, 0, 0, 15, //
                        0, 0.68, 0, 0, 15, //
                        0, 0, 0.68, 0, 15, //
                        0, 0, 0, 1, 0,
                      ]),
                      child: const SizedBox(width: 250, height: 334, child: FittedBox(child: RxPaper())),
                    ),
                  ),
                ),
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kBlack55, kBlack00], stops: [0, 0.3]),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
      Positioned(
        top: top + 18,
        left: 20,
        right: 20,
        child: Row(children: [
          IconBtn('k09c17d', dark: true, round: true, label: 'Back to camera', onTap: () => back(context)),
          const Expanded(child: T('Check your photo', size: 16, w: 700, color: Colors.white, align: TextAlign.center)),
          const SizedBox(width: 44),
        ]),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: GlassSheet(
          opaque: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconTile('k9839a0', size: 52, iconSize: 24, tone: Tone.amber, radius: 16),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T('This photo isn’t clear', size: 22, w: 800, ls: -0.02),
                  SizedBox(height: 3),
                  T('A pharmacist may not be able to read it', size: 14, color: kBody),
                ]),
              ),
            ]),
            const SizedBox(height: 20),
            reason('Blurry', 'Medicine names are hard to read'),
            const SizedBox(height: 10),
            reason('Cut off', 'Doctor’s details at the top are missing'),
            const SizedBox(height: 16),
            const Row(children: [
              Sv('k229fde', size: 16, color: kBody),
              SizedBox(width: 6),
              T('Use good light', size: 13, color: kBody),
              SizedBox(width: 16),
              Sv('k889f55', size: 16, color: kBody),
              SizedBox(width: 6),
              T('Keep all edges in', size: 13, color: kBody),
            ]),
            const SizedBox(height: 22),
            PrimaryButton('Retake photo', icon: const Sv('k7fc711', size: 20, color: Colors.white), onTap: () => back(context)),
            const SizedBox(height: 4),
            SizedBox(height: 48, child: Center(child: LinkButton('Use this photo anyway', onTap: () => go(context, 'RxReview')))),
          ]),
        ),
      ),
    ]);
  }
}

/// The pharmacist couldn't approve the prescription.
class RxRejectedScreen extends ConsumerWidget {
  const RxRejectedScreen({super.key});

  static String reasonText(String? code) => switch (code) {
        'unclear_image' => 'The photo isn’t clear enough to read.',
        'expired' => 'This prescription is too old for these medicines.',
        'missing_doctor_details' => 'The doctor’s name, signature or registration number isn’t visible.',
        'restricted_medicine' => 'One of these medicines can’t be sold online.',
        'not_a_prescription' => 'This doesn’t look like a prescription.',
        _ => 'The pharmacist couldn’t approve it.',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final top = MediaQuery.paddingOf(context).top;
    final live = !ref.watch(sampleModeProvider);
    final o = live && lastOrderId != null ? ref.watch(orderProvider(lastOrderId!)).valueOrNull : null;
    final first = live ? (ref.watch(meProvider).valueOrNull?.name.split(' ').first ?? '') : 'Ananya';
    final storeMobile = '${o?.store?['mobile'] ?? ''}';
    return scene(children: [
      const SoftBackdrop(),
      Positioned(
        top: top + 18,
        left: 20,
        right: 20,
        child: Row(children: [
          IconBtn('k4b8ed7', label: 'Close', onTap: () => go(context, 'Home')),
        ]),
      ),
      Positioned(
        top: top + 80,
        left: 0,
        right: 0,
        child: Center(
          child: SizedBox(
            width: 220,
            height: 220,
            child: Stack(children: [
              const MascotFrames(MascotFrames.worried, halo: Color(0x59E9C08F)),
              Positioned(
                right: 22,
                bottom: 34,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [sh(0, 10, 24, kInk18)]),
                  child: const Center(child: Sv('kc996fa', size: 26, color: kAmber)),
                ),
              ),
            ]),
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: GlassSheet(
          child: VStack(gap: 16, [
            const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T('We couldn’t approve this prescription', size: 24, w: 800, lh: 1.2, ls: -0.02),
              SizedBox(height: 6),
              T('You haven’t been charged anything.', size: 14, color: kBody),
            ]),
            if (live)
              Container(
                padding: const EdgeInsets.all(16),
                decoration:
                    BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kAmberLine)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T(reasonText(o?.rejectionCode), size: 15, w: 700, lh: 1.45),
                  if ((o?.rejectionNote ?? '').isNotEmpty) ...[
                    const SizedBox(height: 6),
                    T('“${o!.rejectionNote}”', size: 15, lh: 1.5, color: kBody),
                  ],
                ]),
              )
            else
            Container(
              padding: const EdgeInsets.all(16),
              decoration:
                  BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kAmberLine)),
              child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Initials('PN',
                      size: 32,
                      fontSize: 10,
                      fg: Colors.white,
                      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kAzure, kSapphire])),
                  SizedBox(width: 10),
                  Rt([R('Priya N., B.Pharm', w: 700, color: kInk), R(' · 4:14 PM')], size: 13, color: kSub),
                ]),
                SizedBox(height: 10),
                Rt([
                  R('“This prescription is dated '),
                  R('12 March 2026', w: 700),
                  R('. For blood pressure medicines we need one from the last 6 months.”'),
                ], size: 15, lh: 1.5),
              ]),
            ),
            VStack(gap: 10, [
              PrimaryButton('Upload a newer prescription',
                  icon: const Sv('k2ed41c', size: 19, color: Colors.white), onTap: () => go(context, 'RxUpload')),
              Row(children: [
                if (ref.watch(liveConfigProvider).on(Feature.doctorConsults))
                Expanded(
                    child: SecondaryButton('Consult a doctor',
                        icon: const Sv('kd4cfa1', size: 18, color: kSapphire), onTap: () => go(context, 'DocHome'))),
                if ((!live || storeMobile.isNotEmpty) && ref.watch(liveConfigProvider).on(Feature.doctorConsults)) const SizedBox(width: 10),
                if (!live || storeMobile.isNotEmpty)
                Expanded(
                    child: SecondaryButton('Call pharmacist',
                        icon: const Sv('k9cd021', size: 18, color: kSapphire),
                        onTap: () => live ? call(storeMobile) : toast(context, 'Calling the pharmacist…'))),
              ]),
            ]),
          ]),
        ),
      ),
      if (ref.watch(liveConfigProvider).on(Feature.swara)) Positioned(
        top: top + 18,
        right: 18,
        child: SwaraPill('Ask Swara', onTap: () => showSwaraSheet(context, firstName: first)),
      ),
    ]);
  }
}

/// The payment didn't go through: the gateway said no, the person closed
/// the payment window, or the bank didn't confirm in time. The order stays,
/// so they can try again, pay cash at the door instead (when the order and
/// the address allow it), or look at the order.
class PaymentFailedScreen extends ConsumerStatefulWidget {
  const PaymentFailedScreen({super.key});

  @override
  ConsumerState<PaymentFailedScreen> createState() => _PaymentFailedScreenState();
}

class _PaymentFailedScreenState extends ConsumerState<PaymentFailedScreen> {
  bool _busy = false;

  /// The server refused cash for this order (409 `cash_not_allowed`).
  CashRule? _cashRefused;

  @override
  void initState() {
    super.initState();
    if (!motionOff) HapticFeedback.heavyImpact();
  }

  /// Switches the order to cash on delivery.
  Future<void> _payCash(OrderInfo o) async {
    setState(() => _busy = true);
    try {
      await ref.read(apiClientProvider).send('POST', '/orders/${o.id}/payment-method', body: const {'paymentMethod': 'cash'});
      ref.invalidate(orderProvider(o.id));
      dataVersion.value++;
      lastOrderId = o.id;
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      replace(context, 'RxPlaced');
    } catch (e) {
      if (!mounted) return;
      final refused = CashRule.fromError(e);
      setState(() {
        _busy = false;
        // Cash refused: only paying online is left; say why.
        if (refused != null) _cashRefused = refused;
      });
      if (refused != null) ref.invalidate(orderProvider(o.id));
      toast(context, refused?.line ?? friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final live = !ref.watch(sampleModeProvider);
    final order = live && payOrderId != null ? ref.watch(orderProvider(payOrderId!)).valueOrNull : null;
    final app = live ? tr('The payment app') : (payMethod == 'Cash on delivery' ? 'Google Pay' : payMethod);
    final first = live ? (ref.watch(meProvider).valueOrNull?.name.split(' ').first ?? '') : 'Ananya';
    final cancelled = live && lastPayOutcome == PayOutcome.cancelled;
    final cfg = ref.watch(liveConfigProvider);
    final pin = '${order?.address?['pincode'] ?? ''}';
    final svc = live && pin.length == 6 ? ref.watch(serviceabilityProvider(pin)).valueOrNull : null;
    // The server lists 'pay_cash' when this order may switch to cash, and
    // says when cash isn't allowed for it (and why).
    final cashRule = _cashRefused ?? order?.cashRule ?? const CashRule();
    final cashOk = order != null &&
        cfg.on(Feature.cashOnDelivery) &&
        (svc?.cod ?? true) &&
        !cashRule.refused &&
        (order.actions.contains('pay_cash') || order.actions.contains('switch_to_cash'));
    final cashLine = live && order != null && cfg.on(Feature.cashOnDelivery) && cashRule.refused;
    return scene(children: [
      const SoftBackdrop(),
      Positioned.fill(
        child: Padding(
          padding: EdgeInsets.fromLTRB(28, 0, 28, cashOk ? 150 : (cashLine ? 110 : 40)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const MascotFrames(MascotFrames.worried, halo: Color(0x59E8A0A0)),
            const SizedBox(height: 10),
            T(cancelled ? 'Payment cancelled' : 'Payment didn’t go through', size: 25, w: 800, ls: -0.02, align: TextAlign.center),
            const SizedBox(height: 8),
            T(
                cancelled
                    ? tr('You closed the payment window. Your order is saved, so you can pay when you’re ready.')
                    : live
                        ? '$app ${tr('didn’t confirm the payment. Your order is saved, so you can try again.')}'
                        : '$app didn’t confirm the payment. Your cart is saved, so you can try again.',
                size: 15,
                lh: 1.5,
                color: kBody,
                align: TextAlign.center),
            if (!cancelled) ...[
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [sh(0, 6, 16, kInk06)]),
                child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Sv('kac6f96', size: 20, color: kSapphire),
                  SizedBox(width: 12),
                  Expanded(
                      child: T('If money left your account, it comes back automatically within 3 to 5 working days.',
                          size: 13, lh: 1.5, color: kInk2)),
                ]),
              ),
            ],
          ]),
        ),
      ),
      Positioned(
        left: 20,
        right: 20,
        bottom: bottom > 0 ? bottom : 22,
        child: Column(children: [
          PrimaryButton(
              live
                  ? (order == null ? (cancelled ? 'Pay now' : 'Try again') : '${tr(cancelled ? 'Pay now' : 'Try again')} · ${order.total}')
                  : 'Try again · ₹590',
              icon: const Sv('kdc769f', size: 18, color: Colors.white),
              enabled: !_busy,
              onTap: () => replace(context, 'RxPaying')),
          if (cashOk) ...[
            const SizedBox(height: 10),
            SecondaryButton('Pay cash on delivery instead', onTap: _busy ? null : () => _payCash(order)),
          ] else if (cashLine) ...[
            const SizedBox(height: 12),
            CashNotAllowedLine(cashRule),
          ],
          const SizedBox(height: 4),
          SizedBox(
              height: 48,
              child: Center(
                  child: live
                      ? LinkButton('See the order', onTap: () {
                          lastOrderId = payOrderId ?? lastOrderId;
                          replace(context, 'OrderDetail');
                        })
                      : LinkButton('Pay another way', onTap: () => replace(context, 'RxCart')))),
        ]),
      ),
      if (ref.watch(liveConfigProvider).on(Feature.swara)) Positioned(
        top: MediaQuery.paddingOf(context).top + 18,
        right: 18,
        child: SwaraPill('Ask Swara', onTap: () => showSwaraSheet(context, firstName: first)),
      ),
    ]);
  }
}
