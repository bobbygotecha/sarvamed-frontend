import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_controller.dart';

import '../core/api/api_client.dart';
import '../core/providers.dart';
import 'css.dart';
import 'dc_bindings.dart';
import 'dc_chrome.dart';
import 'dc_entry.dart';
import 'dc_interact.dart';
import 'dc_node.dart';
import 'dc_render.dart';
import 'dc_top_colors.dart';
import 'dc_widgets.dart' show DcFit;
import '../native/registry.dart';

/// Screen names that live in the bottom-nav shell, and where they go.
const _tabRoutes = {
  'Home': '/home',
  'HomeElder': '/home',
  'Orders': '/orders',
  'FamilyHub': '/family',
  'Records': '/records',
  'Account': '/account',
};

/// Screens whose design is an entry flow rather than an app screen.
const _entryRoutes = {
  'AnimLogin': '/login',
  'SplashSwara': '/',
};

/// Follows a link from a design (`Orders.dc.html`).
void dcNavigate(BuildContext context, String href) {
  final nav = Navigator.of(context, rootNavigator: true);
  if (href == '<back>') {
    nav.maybePop();
    return;
  }
  final name = href.split('/').last.replaceAll('.dc.html', '');
  final router = GoRouter.of(context);
  final tab = _tabRoutes[name];
  if (tab != null) {
    nav.popUntil((r) => r.isFirst);
    router.go(tab);
    return;
  }
  final entry = _entryRoutes[name];
  if (entry != null) {
    final auth = ProviderScope.containerOf(context).read(authStateProvider);
    nav.popUntil((r) => r.isFirst);
    if (entry == '/login') {
      auth.signOut().then((_) => router.go(entry));
    } else {
      router.go(entry);
    }
    return;
  }
  final native = nativeScreens[name];
  if (native != null) {
    nav.push(CupertinoPageRoute<void>(settings: RouteSettings(name: 'n:$name'), builder: native));
    return;
  }
  if (DcScreenState.stack.contains(name)) {
    nav.popUntil((r) => r.settings.name == 'dc:$name');
    return;
  }
  nav.push(MaterialPageRoute<void>(
    settings: RouteSettings(name: 'dc:$name'),
    builder: (_) => DcScreen(name: name),
  ));
}

typedef DcActions = Map<String, void Function(BuildContext context)>;

/// Renders one converted design screen.
class DcScreen extends StatefulWidget {
  const DcScreen({
    super.key,
    required this.name,
    this.tab = false,
    this.node,
    this.actions,
    this.onHref,
    this.keyboardAware = false,
  });

  final String name;

  /// Tab screens sit inside the shell and are not part of the push stack.
  final bool tab;

  /// A parsed screen, for tests.
  final DcNode? node;

  /// Handlers for taps that are not links, keyed by `aria-label` or text.
  final DcActions? actions;

  final DcHrefHandler? onHref;

  /// Keeps the bottom of the screen above the on-screen keyboard.
  final bool keyboardAware;

  static final Map<String, DcNode> _cache = {};

  static Future<DcNode?> load(String name) async {
    final hit = _cache[name];
    if (hit != null) return hit;
    try {
      final raw = await rootBundle.loadString('assets/screens/$name.json');
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final root = json['root'];
      if (root == null) return null;
      final node = DcNode.fromJson(root);
      _cache[name] = node;
      return node;
    } catch (_) {
      return null;
    }
  }

  @override
  State<DcScreen> createState() => DcScreenState();
}

class DcScreenState extends State<DcScreen> {
  static final List<String> stack = [];

  /// The design has no scrolling area of its own, so it is fitted to the screen.
  bool? _fixed;

  /// The screen's main scroller, which the native chrome follows.
  final ScrollController _main = ScrollController();
  String? _title;
  bool _titled = false;

  static const _refreshable = {
    'Home', 'Orders', 'FamilyHub', 'Records', 'Account', 'Notifications', 'Wallet', 'DoseTracker',
  };

  String? _titleOf(DcNode n) {
    String? t;
    n.visit((x) {
      if (t == null && !x.isText && x.tag == 'h1') t = x.plainText;
    });
    return t;
  }

  static bool _scrolls(DcNode n) {
    var found = false;
    n.visit((x) {
      if (found || x.isText) return;
      final o = x.css['overflow-y'] ?? x.css['overflow'];
      if (o == 'auto' || o == 'scroll') found = true;
    });
    return found;
  }

  DcNode? _node;
  bool _missing = false;

  ApiClient? get _api {
    try {
      return ProviderScope.containerOf(context).read(apiClientProvider);
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    if (!widget.tab) stack.add(widget.name);
    final src = widget.node ?? DcScreen._cache[widget.name];
    if (src != null) {
      _node = widget.node == null ? src.deepCopy() : src;
      dcPrepareEntry(widget.name, _node!);
    } else {
      DcScreen.load(widget.name).then((n) {
        if (!mounted) return;
        setState(() {
          _node = n?.deepCopy();
          if (_node != null) dcPrepareEntry(widget.name, _node!);
          _missing = n == null;
        });
        _reload();
      });
    }
    dcDataVersion.addListener(_reload);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loadedOnce && _node != null) {
      _loadedOnce = true;
      _reload();
    }
  }

  bool _loadedOnce = false;

  Future<void> _reload() async {
    final node = _node;
    final api = _api;
    if (node == null || api == null || !mounted) return;
    await dcBindLoad(DcCtx(context, widget.name, node, api));
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _main.dispose();
    dcDataVersion.removeListener(_reload);
    if (!widget.tab) stack.remove(widget.name);
    super.dispose();
  }

  Future<void> _href(BuildContext context, String href) async {
    final go = widget.onHref ?? dcNavigate;
    final root = _node;
    final api = _api;
    if (root != null && api != null && !href.startsWith('<')) {
      await dcBindHref(DcCtx(context, widget.name, root, api), href);
    }
    if (context.mounted) go(context, href);
  }

  Future<void> _action(BuildContext context, DcNode n) async {
    final key = n.attrs['aria-label'] ?? n.plainText;
    final h = widget.actions?[key];
    if (h != null) {
      h(context);
      return;
    }
    final root = _node;
    final api = _api;
    if (root != null && api != null) {
      final handled = await dcBindAction(DcCtx(context, widget.name, root, api), n);
      if (handled) {
        if (mounted) setState(() {});
        return;
      }
    }
    if (dcToggleSwitch(n) || dcSelectSibling(n)) {
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final node = _node;
    if (node == null) {
      return ColoredBox(
        color: const Color(0xFFF3F6FA),
        child: _missing ? Center(child: Text('${widget.name} is not available')) : null,
      );
    }
    final bg = parseColor(node.css['background']) ?? const Color(0xFFF3F6FA);
    final top = MediaQuery.paddingOf(context).top;
    final renderer = DcRenderer(
      onHref: _href,
      onAction: _action,
      mainScroll: _main,
      onChanged: () {
        if (mounted) setState(() {});
      },
    );
    if (!_titled) {
      _titled = true;
      _title = _titleOf(node);
    }
    final topColors = dcTopColors[widget.name];
    final fixed = _fixed ??= !_scrolls(node);
    final screen = AnnotatedRegion<SystemUiOverlayStyle>(
      value: dcDarkTop.contains(widget.name)
          ? SystemUiOverlayStyle.light.copyWith(statusBarColor: const Color(0x00000000))
          : SystemUiOverlayStyle.dark.copyWith(statusBarColor: const Color(0x00000000)),
      child: ColoredBox(
        color: bg,
        child: Column(
          children: [
            // the strip under the status bar continues the top of the design
            Container(
              height: top,
              decoration: BoxDecoration(
                color: topColors == null ? bg : null,
                gradient: topColors == null ? null : LinearGradient(colors: topColors),
              ),
            ),
            Expanded(
              child: Material(
                type: MaterialType.transparency,
                child: LayoutBuilder(
                  builder: (context, cons) {
                    final w = cons.hasBoundedWidth ? cons.maxWidth : 390.0;
                    dcViewWidth = w;
                    dcBindEntry(widget.name, node);
                    final root = renderer.root(node);
                    if (!cons.hasBoundedHeight) return root;
                    final sized = ConstrainedBox(
                      constraints: BoxConstraints.tight(Size(w, cons.maxHeight)),
                      child: fixed ? DcFit(child: root) : root,
                    );
                    if (!widget.keyboardAware) return sized;
                    // Same widgets whether or not the keyboard is up, so the field keeps focus.
                    return Padding(
                      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
                      child: SingleChildScrollView(
                        reverse: true,
                        physics: const NeverScrollableScrollPhysics(),
                        child: sized,
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final chrome = fixed
        ? screen
        : PrimaryScrollController(
            controller: _main,
            // a Scaffold gives the iOS status-bar tap: back to the top
            child: Scaffold(
              backgroundColor: const Color(0x00000000),
              resizeToAvoidBottomInset: false,
              body: DcChrome(
                scroll: _main,
                top: top,
                title: widget.name == 'Home' ? null : _title,
                logo: widget.name == 'Home',
                canBack: !widget.tab,
                refreshable: _refreshable.contains(widget.name),
                child: screen,
              ),
            ),
          );
    // a tap on anything that isn't a field or a button puts the keyboard away
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: chrome,
    );
  }
}
