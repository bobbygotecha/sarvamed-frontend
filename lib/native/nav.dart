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
