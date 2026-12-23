/// Whether the browser may show notifications: 'granted', 'denied',
/// 'default' (not asked yet) or 'unsupported'.
String browserNotificationPermission() => 'unsupported';

/// Asks the browser to show notifications. Call from a click.
Future<bool> requestBrowserNotifications() async => false;

/// Shows a notification while the tab is open (and allowed).
void showBrowserNotification(String title, String body, {void Function()? onClick}) {}
