import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/live_config.dart' show appVersion;
import '../core/providers.dart';
import '../native/kit/actions.dart';
import '../native/kit/kit.dart';
import 'partner_config.dart';
import 'partner_providers.dart';

/// What `GET /app/version` says about this build.
class AppVersionInfo {
  const AppVersionInfo({required this.latest, required this.minimum, required this.forceUpdate, this.updateUrl});

  factory AppVersionInfo.from(Map<String, dynamic> m) => AppVersionInfo(
        latest: '${m['latest'] ?? ''}',
        minimum: '${m['minimum'] ?? ''}',
        forceUpdate: m['forceUpdate'] == true,
        updateUrl: m['updateUrl'] == null || '${m['updateUrl']}'.isEmpty ? null : '${m['updateUrl']}',
      );

  final String latest;
  final String minimum;
  final bool forceUpdate;
  final String? updateUrl;

  /// This build may not be used any more.
  bool mustUpdate(String current) => forceUpdate || (minimum.isNotEmpty && compareVersions(current, minimum) < 0);

  /// A newer build is out.
  bool canUpdate(String current) => latest.isNotEmpty && compareVersions(current, latest) < 0;
}

/// Compares "1.2.10" with "1.2.9" part by part (a build suffix "+5" or
/// "-beta" is ignored). Negative when [a] is older.
int compareVersions(String a, String b) {
  List<int> parts(String v) => [for (final p in v.split(RegExp(r'[+\-]')).first.split('.')) int.tryParse(p.trim()) ?? 0];
  final x = parts(a), y = parts(b);
  for (var i = 0; i < (x.length > y.length ? x.length : y.length); i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d;
  }
  return 0;
}

/// `ios`, `android` or `web`.
String partnerPlatform() {
  if (kIsWeb) return 'web';
  return defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
}

/// The app's version as the server checks it (tests change it).
final partnerAppVersionProvider = Provider<String>((ref) => appVersion);

/// Checks the app's version at launch and when it comes back to the front
/// (at most every 6 hours): a build the server no longer takes gets a
/// screen that only offers the update; an older build gets a banner that
/// can be closed. Says nothing when the server has no `/app/version`.
class PartnerVersionGate extends ConsumerStatefulWidget {
  const PartnerVersionGate({super.key, required this.child});
  final Widget child;

  /// How often a resume checks again.
  static const every = Duration(hours: 6);

  @override
  ConsumerState<PartnerVersionGate> createState() => _PartnerVersionGateState();
}

class _PartnerVersionGateState extends ConsumerState<PartnerVersionGate> with WidgetsBindingObserver {
  AppVersionInfo? _info;
  DateTime? _checked;
  bool _dismissed = false;

  static const _dismissedKey = 'partner_update_dismissed';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final last = _checked;
    if (last == null || DateTime.now().difference(last) >= PartnerVersionGate.every) unawaited(_check());
  }

  Future<void> _check() async {
    if (!mounted) return;
    _checked = DateTime.now();
    final version = ref.read(partnerAppVersionProvider);
    try {
      final m = await ref.read(partnerApiProvider).getMap('/app/version', query: {
        'app': ref.read(partnerAppKindProvider).name,
        'platform': partnerPlatform(),
        'version': version,
      });
      final info = AppVersionInfo.from(m);
      if (!mounted) return;
      final seen = ref.read(keyValueStoreProvider).getString(_dismissedKey);
      setState(() {
        _info = info;
        _dismissed = seen != null && seen == info.latest;
      });
    } catch (_) {
      // No route, offline or an old server: nothing to say.
    }
  }

  void _dismiss() {
    final latest = _info?.latest;
    if (latest != null) ref.read(keyValueStoreProvider).setString(_dismissedKey, latest);
    setState(() => _dismissed = true);
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    final version = ref.watch(partnerAppVersionProvider);
    final title = ref.watch(partnerAppKindProvider).title;
    if (info != null && info.mustUpdate(version)) {
      return Stack(children: [
        // Kept below so the app's state survives; it can't be reached.
        Offstage(child: widget.child),
        Positioned.fill(child: _ForceUpdate(title: title, url: info.updateUrl)),
      ]);
    }
    final banner = info != null && !_dismissed && info.canUpdate(version);
    if (!banner) return widget.child;
    return Stack(children: [
      Positioned.fill(child: widget.child),
      Positioned(
        left: 12,
        right: 12,
        top: MediaQuery.paddingOf(context).top + 8,
        child: _UpdateBanner(title: title, latest: info.latest, url: info.updateUrl, onClose: _dismiss),
      ),
    ]);
  }
}

class _ForceUpdate extends StatelessWidget {
  const _ForceUpdate({required this.title, required this.url});
  final String title;
  final String? url;

  @override
  Widget build(BuildContext context) => Material(
        color: kBg,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(24)),
                      child: const Icon(Icons.system_update_rounded, size: 34, color: kSapphire),
                    ),
                  ),
                  const SizedBox(height: 18),
                  T(tr('Update {0}').replaceAll('{0}', title), size: 22, w: 800, align: TextAlign.center),
                  const SizedBox(height: 8),
                  const T('This version can’t be used any more. Update the app to keep taking orders.',
                      size: 15, lh: 1.45, color: kSub, align: TextAlign.center),
                  const SizedBox(height: 24),
                  if (url != null)
                    PrimaryButton('Update now', onTap: () => openUrl(url!))
                  else
                    const T('Get the new version from the app store, or ask SarvaMed.', size: 14, color: kSub, align: TextAlign.center),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _UpdateBanner extends StatelessWidget {
  const _UpdateBanner({required this.title, required this.latest, required this.url, required this.onClose});
  final String title;
  final String latest;
  final String? url;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Semantics(
              container: true,
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: [sh(0, 10, 30, kInk20)]),
                child: Row(children: [
                  const Icon(Icons.system_update_rounded, color: kSapphire, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      T(tr('A new version of {0} is ready').replaceAll('{0}', title), size: 14, w: 800),
                      T(tr('Version {0}').replaceAll('{0}', latest), size: 12, color: kSub),
                    ]),
                  ),
                  if (url != null) LinkButton('Update', size: 14, onTap: () => openUrl(url!)),
                  Tap(
                    scale: 0.9,
                    label: 'Close',
                    onTap: onClose,
                    child: const SizedBox(width: 40, height: 40, child: Icon(Icons.close_rounded, size: 20, color: kMuted)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}
