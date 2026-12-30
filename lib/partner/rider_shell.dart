import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'partner_shell.dart';
import 'push.dart';
import 'rider/rider_home.dart';
import 'rider/today_screen.dart';

/// The rider's screens in the shell: Deliveries ([RiderHome]) and Today
/// ([RiderToday]), page bodies that this frame gives their titles, the
/// sign-out button ([riderSignOut]: off duty, location stopped, then
/// partnerSignOut) and the footer. Both stay alive once open, so the
/// location tracker and the polling of Deliveries keep running on Today.
class RiderShell extends ConsumerStatefulWidget {
  const RiderShell({super.key});

  @override
  ConsumerState<RiderShell> createState() => _RiderShellState();
}

class _RiderShellState extends ConsumerState<RiderShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    // A tapped notification: its offer or delivery is on Deliveries.
    ref.listen(pushOpenedOrderProvider, (_, id) {
      if (id != null && _tab != 0) setState(() => _tab = 0);
    });
    final signOut = PartnerHeaderButton(
      id: 'rider-signout',
      icon: Icons.logout_rounded,
      symbol: 'rectangle.portrait.and.arrow.right',
      label: 'Sign out',
      onTap: () => riderSignOut(context, ref),
    );
    return PartnerShell(
      title: 'SarvaMed',
      role: 'Rider',
      index: _tab,
      onTab: (i) => setState(() => _tab = i),
      tabs: [
        PartnerTab(
          label: 'Deliveries',
          icon: PartnerIcons.deliveries,
          builder: (_) => PartnerPage(title: 'Deliveries', actions: [signOut], body: const RiderHome()),
        ),
        PartnerTab(
          label: 'Today',
          icon: PartnerIcons.today,
          builder: (_) => PartnerPage(title: 'Today', actions: [signOut], body: const RiderToday()),
        ),
      ],
    );
  }
}
