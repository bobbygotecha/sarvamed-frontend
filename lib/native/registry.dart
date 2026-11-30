import 'package:flutter/widgets.dart';

import 'screens/home.dart';

/// Screens rebuilt natively, by design name. Everything else still renders
/// from the design until its native version lands here.
final Map<String, WidgetBuilder> nativeScreens = {
  'Home': (_) => const HomeScreen(),
};

/// Tab roots (shown inside the shell, never pushed).
const Map<String, String> nativeTabs = {
  'Home': '/home',
  'Orders': '/orders',
  'FamilyHub': '/family',
  'Records': '/records',
  'Account': '/account',
};
