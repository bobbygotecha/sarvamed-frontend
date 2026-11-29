import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/mobile_number.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/sm_button.dart';
import '../auth/auth_controller.dart';

class AccountTab extends ConsumerWidget {
  const AccountTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authStateProvider).session;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(SmSpace.screenMargin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Account', style: SmText.h1.copyWith(color: SmColors.textPrimary)),
            const SizedBox(height: SmSpace.s8),
            if (session != null)
              Text(MobileNumber.pretty(session.mobile),
                  style: SmText.body.copyWith(color: SmColors.textSecondary)),
            const SizedBox(height: SmSpace.s24),
            SmButton(
              key: const Key('signOutButton'),
              label: 'Sign out',
              kind: SmButtonKind.secondary,
              onPressed: () async {
                await ref.read(authStateProvider).signOut();
                if (context.mounted) context.go('/login');
              },
            ),
          ],
        ),
      ),
    );
  }
}
