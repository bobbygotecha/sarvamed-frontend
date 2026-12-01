import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Where crashes and caught errors go. Debug builds print them; a crash
/// service (Sentry or Crashlytics) plugs in here by replacing [reporter].
typedef ErrorReporter = void Function(Object error, StackTrace? stack, {String? context});

ErrorReporter reporter = (error, stack, {context}) {
  debugPrint('[error${context == null ? '' : ' · $context'}] $error');
  if (stack != null && kDebugMode) debugPrintStack(stackTrace: stack, maxFrames: 8);
};

/// Report an error that was handled but should not have happened.
void reportError(Object error, [StackTrace? stack, String? context]) => reporter(error, stack, context: context);

/// Runs the app with every uncaught error (framework, platform and async)
/// sent to [reporter].
Future<void> runReported(Future<void> Function() body) async {
  FlutterError.onError = (d) {
    FlutterError.presentError(d);
    reporter(d.exception, d.stack, context: d.context?.toDescription());
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    reporter(error, stack, context: 'platform');
    return true;
  };
  await runZonedGuarded(body, (e, s) => reporter(e, s, context: 'zone')) ?? Future<void>.value();
}
