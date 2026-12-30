import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../native/kit/kit.dart';
import 'rider_api.dart';
import 'rider_location.dart';
import 'rider_outbox.dart';
import 'rider_providers.dart';
import 'rider_theme.dart';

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
    'upload_failed' || 'file_too_large' => 'The photo didn’t upload. Try again.',
    'proof_pending' => 'Waiting for the pharmacy to approve your photo.',
    'call_not_allowed' => 'Accept the delivery first, then you can call the customer.',
    'phone_missing' => 'There’s no number to call for this order. Call the store.',
    'no_partner' => 'This delivery isn’t assigned to you any more. Pull down to refresh.',
    'call_failed' => 'The call didn’t go through. Try again in a minute.',
    'calling_not_configured' => 'Calling the customer isn’t set up yet. Call the store for help.',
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

/// The colours of a stage (customer order colours: blue on the road, green
/// ready, amber waiting, grey done).
Tone stageTone(RiderStage s) => switch (s) {
      RiderStage.onTheWay => Tone.blue,
      RiderStage.pickup => Tone.green,
      RiderStage.packing => Tone.amber,
      RiderStage.done => Tone.neutral,
    };

/// The icon of a stage.
IconData stageIcon(RiderStage s) => switch (s) {
      RiderStage.onTheWay => Icons.two_wheeler_rounded,
      RiderStage.pickup => Icons.shopping_bag_rounded,
      RiderStage.packing => Icons.inventory_2_rounded,
      RiderStage.done => Icons.check_circle_rounded,
    };

/// A coloured tag for the stage, like the customer's order status pills.
class StagePill extends StatelessWidget {
  const StagePill(this.stage, {super.key});
  final RiderStage stage;

  @override
  Widget build(BuildContext context) {
    final tone = stageTone(stage);
    return RiderTag(stageLabel(stage), bg: tone.bg, fg: tone.fg, size: 13, h: 28);
  }
}

/// A tinted rounded square holding one icon, as the customer app's rows and
/// status cards lead with ([IconTile], with a Material icon).
class RiderTile extends StatelessWidget {
  const RiderTile(this.icon, {super.key, this.tone = Tone.blue, this.size = 44, this.radius = 14});
  final IconData icon;
  final Tone tone;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(radius)),
        child: Icon(icon, size: (size * 0.5).roundToDouble(), color: tone.fg),
      );
}

/// A big, thumb-sized action with an icon (Directions, Call), in the
/// customer app's tinted button style.
class BigAction extends StatelessWidget {
  const BigAction({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        scale: 0.96,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(14)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 20, color: kSapphire),
            const SizedBox(width: 8),
            Flexible(child: T(label, size: 15, w: 700, color: kSapphire, ellipsis: true)),
          ]),
        ),
      );
}

/// A calm message card for an empty list (tile, title, line), drawn like the
/// customer app's [LoadError].
class RiderEmpty extends StatelessWidget {
  const RiderEmpty({super.key, required this.icon, required this.title, required this.body, this.tone = Tone.blue});
  final IconData icon;
  final String title;
  final String body;
  final Tone tone;

  @override
  Widget build(BuildContext context) => Card2(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        child: Column(children: [
          RiderTile(icon, tone: tone, size: 52, radius: 16),
          const SizedBox(height: 12),
          T(title, size: 17, w: 800, ls: -0.01, align: TextAlign.center),
          const SizedBox(height: 4),
          T(body, size: 14, color: kSub, align: TextAlign.center, lh: 1.45),
        ]),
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

/// Says location is off and opens the right Settings page (the customer
/// app's amber notice banner).
class LocationOffBanner extends StatelessWidget {
  const LocationOffBanner({super.key, required this.access, required this.onOpen});
  final RiderLocationAccess access;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final serviceOff = access == RiderLocationAccess.serviceOff;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: RiderNotice(
        icon: Icons.location_off_rounded,
        tone: Tone.amber,
        title: serviceOff ? 'Location is off on this phone' : 'SarvaMed can’t see your location',
        body: 'Pharmacies can’t offer you nearby deliveries and customers can’t follow you.',
        action: serviceOff ? 'Turn on location' : 'Open settings',
        onAction: onOpen,
      ),
    );
  }
}

/// A tinted notice: a white icon tile, a title and a line, and an optional
/// full-width action (48 dp).
class RiderNotice extends StatelessWidget {
  const RiderNotice({super.key, required this.icon, required this.title, required this.body, this.tone = Tone.amber, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String body;
  final Tone tone;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final a = action;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 20, color: tone.fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(title, size: 15, w: 800, color: tone.fg),
              const SizedBox(height: 2),
              T(body, size: 14, color: kInk2, lh: 1.4),
            ]),
          ),
        ]),
        if (a != null) ...[
          const SizedBox(height: 12),
          SecondaryButton(a, height: 48, color: tone.fg, onTap: onAction),
        ],
      ]),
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

/// The header of a pushed rider page, as the customer's detail pages have
/// it (round glass back button, title and a line under it that folds away as
/// the page scrolls), with a [kRiderMinTap] back button (the kit's is 44).
/// Use with `headerHeight: 84` like the customer's pages.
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
      Transform.translate(offset: const Offset(-2, 0), child: const RiderBack()),
      const SizedBox(width: 10),
      Expanded(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          T(title, size: 19 - 2 * t, w: 800, ls: -0.02, ellipsis: true),
          if (s != null)
            ClipRect(
              child: Align(
                alignment: Alignment.topLeft,
                heightFactor: 1 - t,
                child: Opacity(opacity: (1 - t * 1.6).clamp(0.0, 1.0), child: T(s, size: 14, color: kSub, ellipsis: true)),
              ),
            ),
        ]),
      ),
    ]);
  }
}

/// The customer's round glass back button, in a [kRiderMinTap] tap area.
class RiderBack extends StatelessWidget {
  const RiderBack({super.key});

  @override
  Widget build(BuildContext context) => Tap(
        label: 'Back',
        scale: 0.92,
        onTap: () => Navigator.of(context).maybePop(),
        child: const SizedBox(
          width: kRiderMinTap,
          height: kRiderMinTap,
          child: Center(
            child: LiquidGlass(
              width: 44,
              height: 44,
              shape: BoxShape.circle,
              child: Center(child: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: kInk)),
            ),
          ),
        ),
      );
}

/// The sheets' panel colour (the kit's).
const _panel = Color(0xFFF2F4F8);

/// A rider sheet: the customer's sheet, in the rider's look (dark when the
/// rider is), with its title and a 48 dp close button.
Future<R?> showRiderSheet<R>(
  BuildContext context, {
  required String title,
  String? subtitle,
  required Widget Function(BuildContext, ScrollController) builder,
}) {
  final look = ProviderScope.containerOf(context, listen: false).read(riderLookProvider);
  final dark = riderIsDark(context, look);
  return showAppSheet<R>(
    context,
    header: false,
    color: dark ? riderDarkColor(_panel) : _panel,
    builder: (c, sc) => RiderAppearance(
      child: ColoredBox(
        color: _panel,
        child: RiderTextScale(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(kPad, 4, 6, 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T(title, size: 24, w: 800, ls: -0.02),
                      if (subtitle != null) ...[
                        const SizedBox(height: 4),
                        T(subtitle, size: 14, lh: 1.4, color: kSub),
                      ],
                    ]),
                  ),
                ),
                const SizedBox(width: 6),
                Builder(builder: (c) => RiderIconButton(icon: Icons.close_rounded, label: 'Close', onTap: () => Navigator.of(c).pop())),
              ]),
            ),
            Flexible(child: builder(c, sc)),
          ]),
        ),
      ),
    ),
  );
}

/// One choice in a list of reasons: a big white row with a radio.
class RiderChoiceRow extends StatelessWidget {
  const RiderChoiceRow({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Semantics(
          selected: selected,
          child: Tap(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 60),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: selected ? kSapphire : kBorder, width: 1.5),
                boxShadow: cardShadow,
              ),
              child: Row(children: [
                NRadio(value: selected, size: 24),
                const SizedBox(width: 12),
                Expanded(child: T(label, size: 17, w: 700)),
              ]),
            ),
          ),
        ),
      );
}

/// Says the phone is offline (learned from the rider's own calls) and how
/// many marked deliveries wait to be sent.
class RiderOfflineBanner extends ConsumerWidget {
  const RiderOfflineBanner({super.key, this.top = 12});
  final double top;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connection = ref.watch(riderConnectionProvider);
    final outbox = ref.watch(riderOutboxProvider);
    return ListenableBuilder(
      listenable: Listenable.merge([connection, outbox]),
      builder: (_, __) {
        final waiting = outbox.waiting.length;
        if (connection.value && waiting == 0) return const SizedBox();
        return Padding(
          padding: EdgeInsets.only(top: top),
          child: RiderNotice(
            key: const ValueKey('rider-offline'),
            icon: Icons.wifi_off_rounded,
            tone: Tone.amber,
            title: connection.value ? 'Sending what you marked…' : 'You’re offline',
            body: waiting == 0
                ? 'Deliveries may be out of date until you’re back online.'
                : (waiting == 1 ? '1 update will send when you’re back online.' : '$waiting updates will send when you’re back online.'),
            action: waiting > 0 ? 'Try now' : null,
            onAction: waiting > 0 ? () => outbox.flush() : null,
          ),
        );
      },
    );
  }
}

/// What waits to be sent for one delivery, or what the server refused.
class RiderPendingNotice extends StatelessWidget {
  const RiderPendingNotice({super.key, required this.action, this.onFix});
  final RiderAction action;
  final VoidCallback? onFix;

  @override
  Widget build(BuildContext context) {
    final what = switch (action.kind) {
      RiderActionKind.pickup => 'Pickup',
      RiderActionKind.deliver => 'Delivered',
      RiderActionKind.failed => 'Can’t deliver',
      RiderActionKind.proof => 'Photo proof',
    };
    final problem = action.problemError;
    if (problem != null) {
      return RiderNotice(
        icon: Icons.error_outline_rounded,
        tone: Tone.red,
        title: '“$what” wasn’t accepted',
        body: riderErrorText(problem),
        action: onFix == null ? null : 'Fix it',
        onAction: onFix,
      );
    }
    return RiderNotice(
      icon: Icons.cloud_upload_rounded,
      tone: Tone.amber,
      title: '“$what” is saved on this phone',
      body: 'Will send when you’re back online.',
    );
  }
}

/// "5 h 20 m" / "45 m".
String hoursText(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  return h == 0 ? '$m m' : '$h h $m m';
}
