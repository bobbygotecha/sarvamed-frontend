import 'package:flutter/material.dart';

import '../../core/data/api_exception.dart';
import '../../native/kit/kit.dart';
import 'rider_api.dart';
import 'rider_location.dart';

/// What to tell the rider when a call fails.
String riderErrorText(Object? error) {
  final code = error is ApiException ? error.code : null;
  return switch (code) {
    'seal_mismatch' => 'That code doesn’t match the bag. Check the code written on it and try again.',
    'invalid_delivery_code' => 'That code isn’t right. Ask the customer to read their 4-digit code again.',
    'rate_limited' || 'too_many_requests' => 'Too many wrong codes. Wait 15 minutes, then try again.',
    'cash_not_collected' => 'Tick that you collected the cash first.',
    'invalid_amount' => 'Enter the amount like 150 or 150.50.',
    'payment_pending' => 'This order isn’t paid yet. Call the store.',
    'invalid_status_change' => 'This delivery has changed. Pull down to refresh.',
    'not_found' => 'This delivery is no longer yours. Pull down to refresh.',
    'offer_not_accepted' => 'Accept this delivery first.',
    'offer_expired' || 'offer_not_open' || 'offer_taken' => 'This offer has ended.',
    'network' => 'No internet, try again.',
    _ => friendlyError(error),
  };
}

/// The words for a delivery's stage.
String stageLabel(RiderStage s) => switch (s) {
      RiderStage.onTheWay => 'On the way',
      RiderStage.pickup => 'Ready for pickup',
      RiderStage.packing => 'Being packed',
      RiderStage.done => 'Delivered',
    };

/// A coloured tag for the stage.
class StagePill extends StatelessWidget {
  const StagePill(this.stage, {super.key});
  final RiderStage stage;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (stage) {
      RiderStage.onTheWay => (kBlueTint, kSapphire),
      RiderStage.pickup => (kGreenTint, kGreen),
      RiderStage.packing => (kAmberTint, kAmber),
      RiderStage.done => (kLine, kSub),
    };
    return RiderTag(stageLabel(stage), bg: bg, fg: fg, size: 13, h: 28);
  }
}

/// A big, thumb-sized action with an icon (Directions, Call).
class BigAction extends StatelessWidget {
  const BigAction({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(16)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 22, color: kSapphire),
            const SizedBox(width: 8),
            Flexible(child: T(label, size: 16, w: 700, color: kSapphire, ellipsis: true)),
          ]),
        ),
      );
}

/// A number with its caption, for totals.
class StatBox extends StatelessWidget {
  const StatBox({super.key, required this.value, required this.label, this.color = kInk});
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Big text on a narrow phone: the number shrinks to fit its column.
        FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: T(value, size: 24, w: 800, color: color, ls: -0.02)),
        const SizedBox(height: 2),
        T(label, size: 13, w: 600, color: kSub),
      ]);
}

/// "3 items" / "1 item".
String itemsText(int n) => n == 1 ? '1 item' : '$n items';

/// "2.4 km away", or null without both points.
String? awayText(RiderFix? from, RiderPlace to) {
  if (from == null || !to.hasPoint) return null;
  final km = distanceKm(from.lat, from.lng, to.lat!, to.lng!);
  return km < 1 ? '${(km * 1000).round()} m away' : '${km.toStringAsFixed(1)} km away';
}

/// Where the one-time battery tip is remembered.
const kRiderBatteryTipKey = 'rider.batteryTipShown';

/// Says location is off and opens the right Settings page.
class LocationOffBanner extends StatelessWidget {
  const LocationOffBanner({super.key, required this.access, required this.onOpen});
  final RiderLocationAccess access;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final serviceOff = access == RiderLocationAccess.serviceOff;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card2(
        color: kAmberTint,
        shadow: const [],
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.location_off_rounded, color: kAmber),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(serviceOff ? 'Location is off on this phone' : 'SarvaMed can’t see your location', size: 15, w: 800, color: kAmber),
                const SizedBox(height: 2),
                const T('Pharmacies can’t offer you nearby deliveries and customers can’t follow you.', size: 14, color: kAmber, lh: 1.35),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          SecondaryButton(serviceOff ? 'Turn on location' : 'Open settings', height: 48, color: kAmber, onTap: onOpen),
        ]),
      ),
    );
  }
}

/// The largest text size the rider screens follow. The Partner shell stops
/// at 1.3 for the pharmacy counter; riders read on the move, so their screens
/// take the phone's setting up to this.
const kRiderMaxTextScale = 1.6;

/// Rider screens follow the phone's text size up to [kRiderMaxTextScale]
/// (read from the phone itself, past the shell's lower limit).
class RiderTextScale extends StatelessWidget {
  const RiderTextScale({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final phone = MediaQueryData.fromView(View.of(context)).textScaler;
    return MediaQuery(data: mq.copyWith(textScaler: phone.clamp(minScaleFactor: 1, maxScaleFactor: kRiderMaxTextScale)), child: child);
  }
}

/// The smallest tap target on rider screens (one-handed, on the move).
const kRiderMinTap = 48.0;

/// A rounded tag that grows with big text and wraps instead of overflowing.
class RiderTag extends StatelessWidget {
  const RiderTag(this.text, {super.key, this.bg = kBlueTint, this.fg = kSapphire, this.size = 12, this.h = 24, this.w = 700});
  final String text;
  final Color bg;
  final Color fg;
  final double size;
  final double h;
  final int w;

  @override
  Widget build(BuildContext context) => Container(
        constraints: BoxConstraints(minHeight: h),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          T(text, size: size, w: w, color: fg),
        ]),
      );
}

/// A text button at least [kRiderMinTap] square.
class RiderLink extends StatelessWidget {
  const RiderLink(this.label, {super.key, this.onTap, this.size = 15, this.color = kSapphire});
  final String label;
  final VoidCallback? onTap;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        scale: 0.95,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kRiderMinTap, minWidth: kRiderMinTap),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Center(widthFactor: 1, heightFactor: 1, child: T(label, size: size, w: 700, color: onTap == null ? kFaint : color, align: TextAlign.center)),
          ),
        ),
      );
}

/// An icon-only button: [kRiderMinTap] square, read out as [label].
class RiderIconButton extends StatelessWidget {
  const RiderIconButton({super.key, required this.icon, required this.label, required this.onTap, this.color = kSub});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Tap(
        label: label,
        onTap: onTap,
        scale: 0.92,
        child: SizedBox(width: kRiderMinTap, height: kRiderMinTap, child: Center(child: Icon(icon, color: color, size: 24))),
      );
}

/// The header of a rider screen: a [kRiderMinTap] back button (the kit's is
/// smaller) and the title, shrinking as the page scrolls like [TopBar]'s.
TopBar riderTopBar({required String title, String? sub, List<Widget> actions = const []}) =>
    TopBar(back: false, glass: false, actions: actions, center: _RiderTitle(title: title, sub: sub));

class _RiderTitle extends StatelessWidget {
  const _RiderTitle({required this.title, this.sub});
  final String title;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final t = HeaderCollapse.of(context);
    final s = sub;
    return Row(children: [
      Transform.translate(
        offset: const Offset(-12, 0),
        child: RiderIconButton(icon: Icons.arrow_back_rounded, label: 'Back', color: kInk, onTap: () => Navigator.of(context).maybePop()),
      ),
      Expanded(
        child: Transform.translate(
          offset: const Offset(-12, 0),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(title, size: 22 - 5 * t, w: 800, ls: -0.02, ellipsis: true),
            if (s != null && t < 0.6) T(s, size: 14, color: kSub, ellipsis: true),
          ]),
        ),
      ),
    ]);
  }
}
