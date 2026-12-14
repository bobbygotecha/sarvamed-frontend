import 'package:flutter/cupertino.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_controller.dart';
import '../core/live_config.dart';
import 'kit/kit.dart' show toast;
import 'registry.dart';

import '../features/shell/main_shell.dart' show useGlassFooter;
import 'kit/footer_search.dart';
import 'screens/search.dart' show SearchScreen;

/// The five tabs and where they live.
// Profile (Account) isn't a tab: it opens over the app like any page.
const tabRoutes = {'Home': '/home', 'Orders': '/orders', 'FamilyHub': '/family', 'Records': '/records'};

/// Opens a screen by name ("Orders", "MedDetail"). Tabs switch the tab bar
/// (closing anything pushed on top); other screens slide in the iOS way,
/// with swipe-from-the-edge to go back.
/// Medicine search, the way the footer's search bar opens it. On iOS 26 that
/// is under the glass footer, so whatever is on top closes and Home shows
/// first; elsewhere it's its own page.
void openMedicineSearch(BuildContext context) {
  if (!_allowed(context, 'Search')) return;
  if (!useGlassFooter) return go(context, 'Search');
  final nav = Navigator.of(context, rootNavigator: true);
  final router = GoRouter.of(context);
  nav.popUntil((r) => r.isFirst);
  router.go(tabRoutes['Home']!);
  WidgetsBinding.instance.addPostFrameCallback((_) => FooterSearch.instance.open((_) => const SearchScreen()));
}

void go(BuildContext context, String name) {
  if (!_allowed(context, name)) return;
  final nav = Navigator.of(context, rootNavigator: true);
  final tab = tabRoutes[name];
  if (tab != null) {
    final router = GoRouter.of(context);
    nav.popUntil((r) => r.isFirst);
    router.go(tab);
    return;
  }
  if (name == 'AnimLogin' || name == 'SignOut') {
    final router = GoRouter.of(context);
    final auth = ProviderScope.containerOf(context).read(authStateProvider);
    nav.popUntil((r) => r.isFirst);
    auth.signOut().then((_) => router.go('/login'));
    return;
  }
  final b = nativeScreens[name];
  if (b == null) {
    assert(false, 'No screen named $name');
    return;
  }
  nav.push(CupertinoPageRoute<void>(settings: RouteSettings(name: 'n:$name'), builder: b));
}

/// Screens of a part of the app that isn't live yet don't open (an old
/// link or notification may still point at one).
bool _allowed(BuildContext context, String name) {
  try {
    if (liveConfigOf(context).allows(name)) return true;
  } catch (_) {
    return true;
  }
  toast(context, 'Coming soon');
  return false;
}

void back(BuildContext context) => Navigator.of(context, rootNavigator: true).maybePop();

/// Moves on to [name] in place of the current screen (a flow step you can't
/// go back to, like a finished payment). Fades rather than slides.
void replace(BuildContext context, String name) {
  if (!_allowed(context, name)) return;
  final b = nativeScreens[name]!;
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

/// Opens [name] by growing it out of the card that was tapped ([from] is
/// that card's context), as iOS 18's zoom transition does; going back
/// shrinks it into the card again. Swiping from the left edge goes back too,
/// following the finger. [color] is the card's own colour, which the page
/// grows out of.
void zoomTo(BuildContext from, String name, {Color color = const Color(0xFFFFFFFF)}) {
  if (!_allowed(from, name)) return;
  final box = from.findRenderObject() as RenderBox?;
  final b = nativeScreens[name];
  if (box == null || !box.attached || b == null) return go(from, name);
  final origin = box.localToGlobal(Offset.zero) & box.size;
  Navigator.of(from, rootNavigator: true).push(_ZoomRoute(
    origin: origin,
    color: color,
    builder: b,
    settings: RouteSettings(name: 'n:$name'),
  ));
}

class _ZoomRoute extends PageRoute<void> {
  _ZoomRoute({required this.origin, required this.color, required this.builder, super.settings});
  final Rect origin;
  final Color color;
  final WidgetBuilder builder;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 480);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 400);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) => builder(context);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      _Zoom(route: this, animation: animation, child: child);

  // The edge swipe drives the transition directly, the way iOS's own back
  // swipe does: follow the finger, then on release always animate to fully
  // open or fully closed, and only then tell the navigator the swipe is over.
  bool _manual = false;

  /// True while the finger is down or the release is still settling; the page
  /// then follows the controller linearly instead of the usual curve.
  bool get manual => _manual;

  void _dragStart() {
    if (_manual || controller == null) return;
    _manual = true;
    navigator?.didStartUserGesture();
  }

  void _dragBy(double fraction) {
    if (!_manual || controller == null) return;
    controller!.value = (controller!.value - fraction).clamp(0.0, 1.0);
  }

  void _dragEnd(double velocity) {
    final c = controller;
    final nav = navigator;
    if (!_manual || c == null || nav == null) return;
    final close = velocity > 600 || (velocity > -600 && c.value < 0.65);
    if (close && isCurrent) {
      nav.pop();
      c.animateBack(0, duration: Duration(milliseconds: (320 * c.value).round().clamp(60, 320)), curve: Curves.easeOutCubic);
    } else {
      c.animateTo(1, duration: Duration(milliseconds: (320 * (1 - c.value)).round().clamp(60, 320)), curve: Curves.easeOutCubic);
    }
    if (c.isAnimating) {
      void done(AnimationStatus s) {
        if (s == AnimationStatus.completed || s == AnimationStatus.dismissed) {
          c.removeStatusListener(done);
          _finish();
        }
      }

      c.addStatusListener(done);
    } else {
      _finish();
    }
  }

  void _finish() {
    if (!_manual) return;
    _manual = false;
    navigator?.didStopUserGesture();
  }

  @override
  void dispose() {
    _finish();
    super.dispose();
  }
}

class _Zoom extends StatelessWidget {
  const _Zoom({required this.route, required this.animation, required this.child});
  final _ZoomRoute route;
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return LayoutBuilder(builder: (context, box) {
      final screen = Offset.zero & box.biggest;
      return AnimatedBuilder(
        animation: curved,
        builder: (context, _) {
          final t = route.manual ? animation.value : curved.value;
          final r = Rect.lerp(route.origin, screen, t)!;
          final k = r.width / screen.width;
          final radius = 20 * (1 - t) + 2;
          // the card's colour, fading out as the page comes through
          final cover = (1 - t / 0.45).clamp(0.0, 1.0);
          return Stack(children: [
            Positioned.fill(child: IgnorePointer(child: ColoredBox(color: Color.fromRGBO(16, 36, 62, 0.18 * t)))),
            Positioned.fromRect(
              rect: r,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  minWidth: screen.width,
                  maxWidth: screen.width,
                  minHeight: screen.height,
                  maxHeight: screen.height,
                  child: Transform.scale(
                    scale: k,
                    alignment: Alignment.topCenter,
                    child: Stack(children: [
                      Positioned.fill(child: child),
                      if (cover > 0) Positioned.fill(child: IgnorePointer(child: ColoredBox(color: route.color.withValues(alpha: cover)))),
                    ]),
                  ),
                ),
              ),
            ),
            // swipe from the left edge to go back: a fixed strip on the
            // screen's edge, so it never shrinks or moves with the page
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 24,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart: (_) => route._dragStart(),
                onHorizontalDragUpdate: (d) => route._dragBy(d.primaryDelta! / (screen.width * 0.6)),
                onHorizontalDragEnd: (d) => route._dragEnd(d.primaryVelocity ?? 0),
                onHorizontalDragCancel: () => route._dragEnd(0),
              ),
            ),
          ]);
        },
      );
    });
  }
}
