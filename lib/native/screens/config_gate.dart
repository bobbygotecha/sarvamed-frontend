import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/live_config.dart';
import '../kit/actions.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';

/// Stands in front of the whole app when `GET /app/config` says so: the
/// service is down for maintenance, or this build is older than
/// `minAppVersion` and has to be updated first.
class ConfigGate extends ConsumerWidget {
  const ConfigGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(liveConfigProvider);
    if (c.maintenance) {
      return _Blocker(
        title: 'We’ll be right back',
        body: c.maintenanceMessage ?? 'SarvaMed is being updated. Please try again in a little while.',
        cta: 'Try again',
        onTap: () => ref.read(liveConfigProvider.notifier).refresh(),
        frames: MascotFrames.worried,
      );
    }
    if (c.mustUpdate(appVersion)) {
      final url = c.storeUrl;
      return _Blocker(
        title: 'Update SarvaMed',
        body: 'This version is no longer supported. Update to keep ordering medicines and getting reminders.',
        cta: 'Update now',
        onTap: url == null ? null : () => openUrl(url),
        frames: MascotFrames.happy,
      );
    }
    return child;
  }
}

class _Blocker extends StatelessWidget {
  const _Blocker({required this.title, required this.body, required this.cta, required this.onTap, required this.frames});
  final String title;
  final String body;
  final String cta;
  final VoidCallback? onTap;
  final List<String> frames;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Material(
      color: kBg,
      child: Stack(children: [
        const Positioned.fill(child: SoftBackdrop()),
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 0, 28, 40),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              MascotFrames(frames, halo: kHalo45),
              const SizedBox(height: 10),
              T(title, size: 25, w: 800, ls: -0.02, align: TextAlign.center),
              const SizedBox(height: 8),
              T(body, size: 15, lh: 1.5, color: kBody, align: TextAlign.center),
            ]),
          ),
        ),
        if (onTap != null)
          Positioned(
            left: 20,
            right: 20,
            bottom: bottom > 0 ? bottom : 22,
            child: PrimaryButton(cta, onTap: onTap),
          ),
      ]),
    );
  }
}
