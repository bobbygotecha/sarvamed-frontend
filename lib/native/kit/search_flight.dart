import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kit.dart';

/// Opens a search page by flying the footer's search bar up to the top:
/// the bar lifts from [from] (where it sits in the footer) to the page's
/// search field while the page fades in and the keyboard rises. Closing
/// the page with its cross flies the field back down into the footer.
void flyToSearch(BuildContext context, {required Rect from, required String hint, required WidgetBuilder page, String? name}) {
  HapticFeedback.selectionClick();
  Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
    settings: RouteSettings(name: 'n:${name ?? 'Search'}'),
    transitionDuration: const Duration(milliseconds: 520),
    reverseTransitionDuration: const Duration(milliseconds: 440),
    pageBuilder: (c, animation, _) => _Flight(animation: animation, from: from, hint: hint, child: page(c)),
  ));
}

/// Lets the page's [SearchHeader] hide its own field while the flying bar
/// stands in for it, and tell the flight where that field is.
class SearchFlightScope extends InheritedWidget {
  const SearchFlightScope({super.key, required this.animation, required this.target, required super.child});
  final Animation<double> animation;

  /// The page's search field on screen, once it has been laid out.
  final ValueNotifier<Rect?> target;

  static SearchFlightScope? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SearchFlightScope>();

  @override
  bool updateShouldNotify(SearchFlightScope old) => animation != old.animation;
}

class _Flight extends StatefulWidget {
  const _Flight({required this.animation, required this.from, required this.hint, required this.child});
  final Animation<double> animation;
  final Rect from;
  final String hint;
  final Widget child;

  @override
  State<_Flight> createState() => _FlightState();
}

class _FlightState extends State<_Flight> {
  final _target = ValueNotifier<Rect?>(null);

  @override
  void dispose() {
    _target.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.animation;
    final move = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    final fade = CurvedAnimation(parent: a, curve: const Interval(0.1, 0.75, curve: Curves.easeOut));
    final top = MediaQuery.paddingOf(context).top;
    final width = MediaQuery.sizeOf(context).width;
    // Where SearchHeader puts its field, until it reports the real place.
    final guess = Rect.fromLTWH(20, top + 18, width - 40 - 54, 48);
    return SearchFlightScope(
      animation: a,
      target: _target,
      child: Stack(children: [
        FadeTransition(opacity: fade, child: widget.child),
        AnimatedBuilder(
          animation: Listenable.merge([a, _target]),
          builder: (context, _) {
            if (a.status == AnimationStatus.completed || a.status == AnimationStatus.dismissed) {
              return const SizedBox.shrink();
            }
            final t = move.value;
            final rect = Rect.lerp(widget.from, _target.value ?? guess, t)!;
            return Positioned.fromRect(
              rect: rect,
              child: IgnorePointer(child: _FlyingBar(hint: widget.hint, t: t)),
            );
          },
        ),
      ]),
    );
  }
}

/// The search bar mid-flight: the footer's bar (centred words, upload
/// button) turning into the page's field (words at the start).
class _FlyingBar extends StatelessWidget {
  const _FlyingBar({required this.hint, required this.t});
  final String hint;
  final double t;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(29 - 5 * t),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xF7FFFFFF), Color(0xEBF8FAFD)],
          ),
          border: Border.all(color: const Color(0xE6FFFFFF)),
          boxShadow: [
            BoxShadow(color: const Color(0x1A10243E), blurRadius: 28 - 12 * t, offset: Offset(0, 10 - 6 * t)),
          ],
        ),
        padding: EdgeInsets.only(left: 20 - 4 * t, right: 8),
        child: Row(children: [
          const Sv('k058f30', size: 19, color: kSub),
          const SizedBox(width: 10),
          Expanded(
            child: Align(
              alignment: Alignment.lerp(Alignment.center, Alignment.centerLeft, t)!,
              child: T(hint, size: 17 - t, w: 500, color: kMuted, maxLines: 1, ellipsis: true),
            ),
          ),
          Opacity(
            opacity: (1 - t * 2).clamp(0.0, 1.0),
            child: const SizedBox(width: 44, child: Icon(Icons.document_scanner_outlined, size: 22, color: kInk2)),
          ),
        ]),
      );
}
