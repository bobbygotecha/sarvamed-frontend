/// Browser notifications for the Partner website (the pharmacy counter PC).
/// Elsewhere these do nothing.
library;

export 'browser_alerts_stub.dart' if (dart.library.js_interop) 'browser_alerts_web.dart';
