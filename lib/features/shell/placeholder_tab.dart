import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/swara.dart';

/// Stands in for tabs that are built in later phases.
class PlaceholderTab extends StatelessWidget {
  const PlaceholderTab({
    super.key,
    required this.title,
    required this.message,
    this.mood = SwaraMood.reading,
  });

  final String title;
  final String message;
  final SwaraMood mood;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(SmSpace.screenMargin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: SmText.h1.copyWith(color: SmColors.textPrimary)),
            const Spacer(),
            Center(child: Swara(mood: mood, size: 160)),
            const SizedBox(height: SmSpace.s16),
            Center(
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: SmText.body.copyWith(color: SmColors.textSecondary),
              ),
            ),
            const Spacer(flex: 2),
          ],
        ),
      ),
    );
  }
}
