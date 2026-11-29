import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';

enum SmBadgeKind { success, warning, danger, info, care, neutral }

/// Status pill. Semantic colours only appear as a tint with darker text.
class SmBadge extends StatelessWidget {
  const SmBadge(this.label, {super.key, this.kind = SmBadgeKind.neutral, this.icon});

  final String label;
  final SmBadgeKind kind;
  final IconData? icon;

  (Color text, Color bg) get _colors => switch (kind) {
        SmBadgeKind.success => (SmColors.successText, SmColors.successTint),
        SmBadgeKind.warning => (SmColors.warningText, SmColors.warningTint),
        SmBadgeKind.danger => (SmColors.dangerText, SmColors.dangerTint),
        SmBadgeKind.info => (SmColors.info, SmColors.infoTint),
        SmBadgeKind.care => (SmColors.careTealText, SmColors.careTealTint),
        SmBadgeKind.neutral => (SmColors.textBody, SmColors.mist),
      };

  @override
  Widget build(BuildContext context) {
    final (text, bg) = _colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(SmRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: text),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: SmText.small.copyWith(
              color: text,
              fontWeight: FontWeight.w700,
              fontSize: 12,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}
