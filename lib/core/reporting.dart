import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Where crashes and caught errors go. They are always printed in debug
/// builds; with a Sentry key (`--dart-define=SENTRY_DSN=...`) they also go
/// to Sentry. Without a key nothing leaves the phone.
typedef ErrorReporter = void Function(Object error, StackTrace? stack, {String? context});

ErrorReporter reporter = (error, stack, {context}) {
  debugPrint('[error${context == null ? '' : ' · $context'}] $error');
  if (stack != null && kDebugMode) debugPrintStack(stackTrace: stack, maxFrames: 8);
};

/// Report an error that was handled but should not have happened.
void reportError(Object error, [StackTrace? stack, String? context]) => reporter(error, stack, context: context);

/// Sentry's project key, given at build time. Empty: crash reporting is off.
const sentryDsn = String.fromEnvironment('SENTRY_DSN');

/// Runs the app with every uncaught error (framework, platform and async)
/// sent to [reporter], and to Sentry when [sentryDsn] is set.
void runReported(Future<void> Function() body) {
  if (sentryDsn.isEmpty) return _guarded(body);
  final local = reporter;
  reporter = (error, stack, {context}) {
    local(error, stack, context: context);
    Sentry.captureException(error, stackTrace: stack);
  };
  SentryFlutter.init(
    (o) {
      o.dsn = sentryDsn;
      o.environment = kReleaseMode ? 'production' : 'development';
      // health data: never attach who the user is or what they typed
      o.sendDefaultPii = false;
      o.tracesSampleRate = 0.1;
    },
    appRunner: () => _guarded(body),
  );
}

void _guarded(Future<void> Function() body) {
  FlutterError.onError = (d) {
    FlutterError.presentError(d);
    reporter(d.exception, d.stack, context: d.context?.toDescription());
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    reporter(error, stack, context: 'platform');
    return true;
  };
  runZonedGuarded(body, (e, s) => reporter(e, s, context: 'zone'));
}
