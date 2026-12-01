import 'package:flutter/cupertino.dart';
import 'package:flutter/widgets.dart';

import '../dc/dc_screen.dart' show dcNavigate;
import 'registry.dart';

/// Opens a screen by its design name ("Orders", "MedDetail"). Native screens
/// slide in with the iOS transition (swipe from the edge to go back); screens
/// not rebuilt natively yet fall back to the design renderer.
void go(BuildContext context, String name) {
  if (nativeScreens.containsKey(name) && !nativeTabs.containsKey(name)) {
    Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(
      settings: RouteSettings(name: 'n:$name'),
      builder: nativeScreens[name]!,
    ));
    return;
  }
  dcNavigate(context, '$name.dc.html');
}

void back(BuildContext context) => Navigator.of(context, rootNavigator: true).maybePop();

/// Moves on to [name] in place of the current screen (a flow step you can't
/// go back to, like a finished payment). Fades rather than slides.
void replace(BuildContext context, String name) {
  final b = nativeScreens[name];
  if (b == null) {
    dcNavigate(context, '$name.dc.html');
    return;
  }
  Navigator.of(context, rootNavigator: true).pushReplacement(PageRouteBuilder<void>(
    settings: RouteSettings(name: 'n:$name'),
    transitionDuration: const Duration(milliseconds: 420),
    pageBuilder: (c, _, __) => b(c),
    transitionsBuilder: (_, a, __, child) => FadeTransition(
      opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
      child: ScaleTransition(
          scale: Tween(begin: 1.03, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: child),
    ),
  ));
}
