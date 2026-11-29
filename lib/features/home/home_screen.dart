import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/greeting.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/sm_card.dart';
import '../../core/widgets/swara.dart';
import '../auth/auth_controller.dart';

/// First version of Home: greeting and a hello from Swara. The real
/// dashboard (refills, family, quick actions) is the next phase.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final name = ref.watch(authStateProvider).session?.name;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
            SmSpace.screenMargin, SmSpace.s16, SmSpace.screenMargin, 120),
        children: [
          Text(
            name == null ? greetingFor(now) : '${greetingFor(now)}, $name',
            style: SmText.h1.copyWith(color: SmColors.textPrimary),
          ),
          const SizedBox(height: SmSpace.s4),
          Text('How is your family today?',
              style: SmText.body.copyWith(color: SmColors.textSecondary)),
          const SizedBox(height: SmSpace.sectionGap),
          SmCard(
            child: Row(
              children: [
                const Swara(size: 88, halo: false),
                const SizedBox(width: SmSpace.s16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Your health space is ready',
                          style: SmText.section.copyWith(color: SmColors.textPrimary)),
                      const SizedBox(height: SmSpace.s4),
                      Text(
                        'Refills, family profiles and records will appear here.',
                        style: SmText.small.copyWith(color: SmColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
