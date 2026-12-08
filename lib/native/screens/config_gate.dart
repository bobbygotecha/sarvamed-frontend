import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/live_config.dart';
import '../kit/actions.dart';
import '../kit/brand_logo.dart';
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
      return _Blocker(
        title: 'Update',
        logoInTitle: true,
        body: 'This version is no longer supported. Update to keep ordering medicines and getting reminders.',
        cta: !kIsWeb && Platform.isIOS ? 'Update on the App Store' : 'Update on Google Play',
        onTap: () => openUrl(storeLink(c.storeUrl)),
        frames: MascotFrames.happy,
      );
    }
    return child;
  }
}

/// The store page to update from: the config's `storeUrl` for this
/// platform, or else a store search for SarvaMed, so the button always
/// leads somewhere.
String storeLink(String? fromConfig) {
  if (fromConfig != null && fromConfig.isNotEmpty) return fromConfig;
  if (!kIsWeb && Platform.isIOS) return 'itms-apps://search.itunes.apple.com/WebObjects/MZSearch.woa/wa/search?media=software&term=SarvaMed';
  return 'https://play.google.com/store/search?q=SarvaMed&c=apps';
}

class _Blocker extends StatelessWidget {
  const _Blocker({
    required this.title,
    required this.body,
    required this.cta,
    required this.onTap,
    required this.frames,
    this.logoInTitle = false,
  });
  final String title;

  /// The title reads "<title> [logo]", the wordmark standing for the name.
  final bool logoInTitle;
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
              if (!logoInTitle) ...[const BrandLogo(height: 30), const SizedBox(height: 18)],
              MascotFrames(frames, halo: kHalo45),
              const SizedBox(height: 10),
              if (logoInTitle)
                Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.center, children: [
                  T(title, size: 25, w: 800, ls: -0.02),
                  const SizedBox(width: 10),
                  const Padding(padding: EdgeInsets.only(top: 2), child: BrandLogo(height: 30)),
                ])
              else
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
