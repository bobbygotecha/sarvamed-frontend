import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import '../../native/kit/kit.dart';
import '../data/key_value_store.dart';

/// Face ID (or the phone's passcode) to open SarvaMed.
///
/// Locks when the app starts and when it comes back after more than 30
/// seconds in the background. Off in tests, where there is no Face ID.
abstract final class AppLock {
  static bool enabled = false;
  static final on = ValueNotifier<bool>(false);
  static KeyValueStore? _store;
  static final _auth = LocalAuthentication();

  static Future<void> load(KeyValueStore store) async {
    _store = store;
    on.value = store.getString('app_lock') == 'on';
  }

  /// Asks for Face ID. True when the person is who they should be.
  static Future<bool> check(String reason) async {
    if (!enabled) return true;
    try {
      if (!await _auth.isDeviceSupported()) return false;
      return await _auth.authenticate(localizedReason: reason, options: const AuthenticationOptions(stickyAuth: true));
    } on PlatformException {
      return false;
    }
  }

  /// Turns the lock on (after a Face ID check) or off. Returns the new state.
  static Future<bool> set(bool value) async {
    if (value && enabled) {
      if (!await _auth.isDeviceSupported()) return on.value;
      if (!await check('Turn on Face ID for SarvaMed')) return on.value;
    }
    on.value = value;
    await _store?.setString('app_lock', value ? 'on' : 'off');
    return value;
  }
}

/// Covers the app with a lock screen until Face ID passes.
class AppLockGate extends StatefulWidget {
  const AppLockGate({super.key, required this.child});
  final Widget child;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  late bool _locked = AppLock.enabled && AppLock.on.value;
  DateTime? _away;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!AppLock.enabled || !AppLock.on.value) return;
    if (state == AppLifecycleState.paused) {
      _away ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final away = _away;
      _away = null;
      if (!_asking && away != null && DateTime.now().difference(away) > const Duration(seconds: 30)) {
        setState(() => _locked = true);
        _unlock();
      }
    }
  }

  Future<void> _unlock() async {
    if (_asking) return;
    _asking = true;
    final ok = await AppLock.check('Unlock SarvaMed');
    _asking = false;
    // Face ID itself sends the app to the background and back; don't count that.
    _away = null;
    if (ok && mounted) {
      HapticFeedback.lightImpact();
      setState(() => _locked = false);
    }
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        widget.child,
        if (_locked)
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kNavyDeep, kNavy]),
              ),
              child: SafeArea(
                child: Column(children: [
                  const Spacer(flex: 3),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Image.asset('assets/brand/app_icon.png', width: 88, height: 88),
                  ),
                  const SizedBox(height: 22),
                  const T('SarvaMed is locked', size: 22, w: 800, color: Colors.white),
                  const SizedBox(height: 6),
                  const T('Your family’s health records stay private.', size: 14, color: kOnDark),
                  const Spacer(flex: 4),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
                    child: Tap(
                      onTap: _unlock,
                      child: Container(
                        height: 54,
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                        child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(Icons.face_retouching_natural, size: 22, color: kSapphire),
                          SizedBox(width: 10),
                          T('Unlock with Face ID', size: 16, w: 800, color: kSapphire),
                        ]),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
      ]);
}
