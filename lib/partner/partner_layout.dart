import 'package:flutter/material.dart';

import '../native/kit/kit.dart';

/// Pages stay this wide at most, so they read well on the counter PC.
const kPartnerMaxWidth = 760.0;

/// Wide enough for the queue and the open order side by side.
const kPartnerTwoPaneWidth = 1000.0;

bool partnerTwoPane(BuildContext context) => MediaQuery.sizeOf(context).width >= kPartnerTwoPaneWidth;

/// Centres [child] at most [maxWidth] wide (nothing changes on a phone).
class PartnerWidth extends StatelessWidget {
  const PartnerWidth({super.key, required this.child, this.maxWidth = kPartnerMaxWidth});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}

/// Nothing to show yet: an icon, a line and what to do about it.
class PartnerEmpty extends StatelessWidget {
  const PartnerEmpty({super.key, required this.icon, required this.title, this.body, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String? body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(18)),
            child: Icon(icon, size: 26, color: kSapphire),
          ),
          const SizedBox(height: 14),
          T(title, size: 16, w: 800, align: TextAlign.center),
          if (body != null) ...[
            const SizedBox(height: 6),
            T(body!, size: 14, lh: 1.45, color: kSub, align: TextAlign.center),
          ],
          if (action != null && onAction != null) ...[
            const SizedBox(height: 12),
            LinkButton(action!, size: 14, onTap: onAction),
          ],
        ]),
      );
}
