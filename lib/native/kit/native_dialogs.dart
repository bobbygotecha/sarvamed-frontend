import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

/// Apple's own alerts, action sheets and pull-down menus (iOS only). They
/// open in their own window above the app, so they never move with a page.
/// Elsewhere (Android, tests, `SARVAMED_NO_GLASS`) callers keep the app's
/// own dialogs.
final bool nativeDialogsOn = !kIsWeb &&
    Platform.isIOS &&
    !Platform.environment.containsKey('FLUTTER_TEST') &&
    !const bool.fromEnvironment('SARVAMED_NO_GLASS') &&
    !const bool.fromEnvironment('SARVAMED_NO_NATIVE_DIALOGS');

const _ch = MethodChannel('uikit_tab_bar/dialogs');

/// Where the finger last went down, so menus and sheets grow from there.
Offset? _lastTap;
bool _tracking = false;

/// Call once at start-up.
void trackTaps() {
  if (_tracking) return;
  _tracking = true;
  GestureBinding.instance.pointerRouter.addGlobalRoute((e) {
    if (e is PointerDownEvent) _lastTap = e.position;
  });
}

Map<String, Object?> get _at => {if (_lastTap != null) 'x': _lastTap!.dx, if (_lastTap != null) 'y': _lastTap!.dy};

/// One button of an alert or action sheet.
class NativeAction {
  const NativeAction(this.label, {this.cancel = false, this.destructive = false, this.preferred = false});
  final String label;
  final bool cancel;
  final bool destructive;
  final bool preferred;

  Map<String, Object?> get _json => {
        't': label,
        'style': cancel ? 'cancel' : (destructive ? 'destructive' : 'default'),
        if (preferred) 'preferred': true,
      };
}

/// Apple's alert. Returns the index of the button tapped, or null if it
/// couldn't be shown.
Future<int?> nativeAlert(String title, String message, List<NativeAction> actions) async {
  try {
    final r = await _ch.invokeMethod<int>('alert', {
      'title': title,
      'message': message,
      'actions': [for (final a in actions) a._json],
    });
    return (r == null || r < 0) ? null : r;
  } catch (_) {
    return null;
  }
}

/// Apple's action sheet, from the last tap. Returns the index tapped, -1 for
/// Cancel, or null if it couldn't be shown.
Future<int?> nativeSheet(List<NativeAction> actions, {String? title, String? message, required String cancel}) async {
  try {
    final r = await _ch.invokeMethod<int>('sheet', {
      'title': title,
      'message': message,
      'cancel': cancel,
      'actions': [for (final a in actions) a._json],
      ..._at,
    });
    return (r == null || r == -2) ? null : r;
  } catch (_) {
    return null;
  }
}

/// Apple's pull-down menu, from the last tap, with a tick on [current].
/// Returns the index chosen, -1 when closed without a choice, or null when
/// no menu could be shown (the caller then shows its own sheet).
Future<int?> nativeMenu(List<String> items, {String? title, int? current, Set<int> destructive = const {}}) async {
  try {
    final r = await _ch.invokeMethod<int>('menu', {
      'title': title ?? '',
      'items': [
        for (final (i, t) in items.indexed) {'t': t, if (i == current) 'on': true, if (destructive.contains(i)) 'destructive': true},
      ],
      ..._at,
    });
    return (r == null || r == -2) ? null : r;
  } catch (_) {
    return null;
  }
}
