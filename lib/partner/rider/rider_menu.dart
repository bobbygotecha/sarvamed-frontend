import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../native/kit/kit.dart';
import '../partner_help.dart';
import '../partner_shell.dart';
import '../pharmacy/store_extras.dart' show AlertSettingsGroup;
import 'rider_home.dart';
import 'rider_theme.dart';
import 'rider_ui.dart';

/// One entry of the rider's header menu, for a shell that draws its own
/// (a native menu): [riderMenuItems].
class RiderMenuItem {
  const RiderMenuItem({required this.id, required this.label, required this.icon, required this.symbol, required this.onTap, this.destructive = false});
  final String id;
  final String label;
  final IconData icon;

  /// The SF Symbol for the native glass bar.
  final String symbol;
  final VoidCallback onTap;
  final bool destructive;
}

/// What the rider's header menu holds: the look (Light / Dark / Auto),
/// Contact SarvaMed and Sign out.
List<RiderMenuItem> riderMenuItems(BuildContext context, WidgetRef ref) => [
      RiderMenuItem(
        id: 'rider-look',
        label: 'Appearance',
        icon: Icons.contrast_rounded,
        symbol: 'circle.lefthalf.filled',
        onTap: () => unawaited(showRiderLook(context)),
      ),
      RiderMenuItem(
        id: 'rider-alert',
        label: 'Offer sound',
        icon: Icons.notifications_active_rounded,
        symbol: 'bell',
        onTap: () => unawaited(showRiderAlertSettings(context)),
      ),
      RiderMenuItem(
        id: 'rider-help',
        label: 'Contact SarvaMed',
        icon: Icons.support_agent_rounded,
        symbol: 'questionmark.circle',
        onTap: () => unawaited(showPartnerHelp(context, ref)),
      ),
      RiderMenuItem(
        id: 'rider-signout',
        label: 'Sign out',
        icon: Icons.logout_rounded,
        symbol: 'rectangle.portrait.and.arrow.right',
        destructive: true,
        onTap: () => unawaited(riderSignOut(context, ref)),
      ),
    ];

/// The header button that opens the rider's menu ([showRiderMenu]); the
/// shell puts it where the Sign out button was.
PartnerHeaderButton riderMenuButton(BuildContext context, WidgetRef ref) => PartnerHeaderButton(
      id: 'rider-menu',
      icon: Icons.more_horiz_rounded,
      symbol: 'ellipsis',
      label: 'Menu',
      onTap: () => unawaited(showRiderMenu(context, ref)),
    );

/// The menu as a rider sheet: the look picker on top, then the items.
Future<void> showRiderMenu(BuildContext context, WidgetRef ref) async {
  final items = riderMenuItems(context, ref).where((i) => i.id != 'rider-look').toList();
  final picked = await showRiderSheet<RiderMenuItem>(
    context,
    title: 'Menu',
    builder: (c, sc) => SheetList(controller: sc, padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
      const Label('APPEARANCE'),
      const SizedBox(height: 10),
      const RiderLookPicker(),
      const SizedBox(height: 20),
      NGroup([
        for (final i in items)
          NRow(
            key: ValueKey(i.id),
            leading: RiderTile(i.icon, tone: i.destructive ? Tone.red : Tone.blue, size: 40, radius: 12),
            title: i.label,
            chevron: !i.destructive,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            onTap: () => Navigator.of(c).pop(i),
          ),
      ], inset: 72),
    ]),
  );
  if (picked != null && context.mounted) picked.onTap();
}

/// How a new offer rings on this phone (the tone, vibration, ring until
/// opened): the Partner app's alert settings, shared with the pharmacy.
Future<void> showRiderAlertSettings(BuildContext context) => showRiderSheet<void>(
      context,
      title: 'Offer sound',
      subtitle: 'How a new delivery rings on this phone',
      builder: (c, sc) => SheetList(controller: sc, padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: const [AlertSettingsGroup()]),
    );

/// The look picker alone, as a sheet.
Future<void> showRiderLook(BuildContext context) => showRiderSheet<void>(
      context,
      title: 'Appearance',
      subtitle: 'Dark is easier on the eyes at night',
      builder: (c, sc) => SheetList(controller: sc, padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: const [RiderLookPicker()]),
    );

/// Auto / Light / Dark as three big buttons (Auto follows the phone).
class RiderLookPicker extends ConsumerWidget {
  const RiderLookPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final look = ref.watch(riderLookProvider);
    Widget option(RiderLook l, IconData icon, String label) {
      final on = look == l;
      return Expanded(
        child: Semantics(
          selected: on,
          button: true,
          child: Tap(
            key: ValueKey('rider-look-${l.name}'),
            scale: 0.96,
            onTap: () {
              HapticFeedback.selectionClick();
              unawaited(ref.read(riderLookProvider.notifier).set(l));
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              decoration: BoxDecoration(
                color: on ? kSapphire : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: on ? kSapphire : kBorder, width: 1.5),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 22, color: on ? Colors.white : kSapphire),
                const SizedBox(height: 4),
                T(label, size: 15, w: 700, color: on ? Colors.white : kInk, align: TextAlign.center),
              ]),
            ),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      HStack(gap: 10, [
        option(RiderLook.auto, Icons.brightness_auto_rounded, 'Auto'),
        option(RiderLook.light, Icons.light_mode_rounded, 'Light'),
        option(RiderLook.dark, Icons.dark_mode_rounded, 'Dark'),
      ]),
      const SizedBox(height: 8),
      const T('Auto follows your phone’s setting.', size: 13, color: kSub),
    ]);
  }
}
