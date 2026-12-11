import 'package:flutter/material.dart';

/// Search on the iOS 26 footer, Apple's way: the footer's own glass search
/// bar becomes the text field above the keyboard (the tabs fold into a
/// glass close button beside it), and the search page appears under it.
///
/// This holds what is being searched: which page is open under the footer
/// and the words typed. The native footer types into it and closes it; the
/// shell shows the page ([FooterSearchLayer]); the page's [SearchHeader]
/// reads and writes the words.
class FooterSearch extends ChangeNotifier {
  FooterSearch._();

  static final instance = FooterSearch._();

  WidgetBuilder? _page;
  String _text = '';

  /// The open search page, or null when search is closed.
  WidgetBuilder? get page => _page;
  bool get isOpen => _page != null;

  /// The words in the field.
  String get text => _text;

  void open(WidgetBuilder page) {
    _page = page;
    _text = '';
    notifyListeners();
  }

  void close() {
    if (_page == null) return;
    _page = null;
    _text = '';
    notifyListeners();
  }

  /// Bumped to ask the footer's field to let the keyboard go (the results
  /// were scrolled); tapping the field brings it back.
  final blurs = ValueNotifier<int>(0);

  void putKeyboardAway() => blurs.value++;

  void type(String text) {
    if (text == _text) return;
    _text = text;
    notifyListeners();
  }
}

/// Marks a search page shown under the footer: its [SearchHeader] then
/// draws no field of its own and follows the footer's field instead.
class FooterSearchScope extends InheritedWidget {
  const FooterSearchScope({super.key, required super.child});

  static bool of(BuildContext context) => context.getInheritedWidgetOfExactType<FooterSearchScope>() != null;

  @override
  bool updateShouldNotify(FooterSearchScope old) => false;
}

/// The open search page, faded in over the tab's screen and under the
/// footer. It stays while it fades out after closing.
class FooterSearchLayer extends StatefulWidget {
  const FooterSearchLayer({super.key});

  @override
  State<FooterSearchLayer> createState() => _FooterSearchLayerState();
}

class _FooterSearchLayerState extends State<FooterSearchLayer> with SingleTickerProviderStateMixin {
  late final _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    reverseDuration: const Duration(milliseconds: 240),
  );
  WidgetBuilder? _shown;
  // a new key per opening, so each search starts fresh
  int _opening = 0;

  @override
  void initState() {
    super.initState();
    FooterSearch.instance.addListener(_changed);
    _changed();
  }

  void _changed() {
    final page = FooterSearch.instance.page;
    if (page != null && page != _shown) {
      setState(() {
        _shown = page;
        _opening++;
      });
      _fade.forward();
    } else if (page == null && _shown != null) {
      _fade.reverse().whenComplete(() {
        if (mounted && FooterSearch.instance.page == null) setState(() => _shown = null);
      });
    }
  }

  @override
  void dispose() {
    FooterSearch.instance.removeListener(_changed);
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final page = _shown;
    if (page == null) return const SizedBox.shrink();
    final curve = CurvedAnimation(parent: _fade, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return IgnorePointer(
      ignoring: !FooterSearch.instance.isOpen,
      child: FadeTransition(
        opacity: curve,
        child: AnimatedBuilder(
          animation: curve,
          builder: (_, child) => Transform.translate(offset: Offset(0, 14 * (1 - curve.value)), child: child),
          // Starting to scroll the results puts the keyboard away, as in
          // Apple's apps.
          child: NotificationListener<ScrollStartNotification>(
            onNotification: (n) {
              if (n.dragDetails != null) FooterSearch.instance.putKeyboardAway();
              return false;
            },
            child: FooterSearchScope(child: KeyedSubtree(key: ValueKey(_opening), child: Builder(builder: page))),
          ),
        ),
      ),
    );
  }
}
