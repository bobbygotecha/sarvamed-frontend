import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_controller.dart';

import 'css.dart';
import 'dc_node.dart';
import 'dc_render.dart';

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
  });

  final String name;

  /// Tab screens sit inside the shell and are not part of the push stack.
  final bool tab;

  /// A parsed screen, for tests.
  final DcNode? node;

  /// Handlers for taps that are not links, keyed by `aria-label` or text.
  final DcActions? actions;

  final DcHrefHandler? onHref;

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

  DcNode? _node;
  bool _missing = false;

  @override
  void initState() {
    super.initState();
    if (!widget.tab) stack.add(widget.name);
    _node = widget.node ?? DcScreen._cache[widget.name];
    if (_node == null) {
      DcScreen.load(widget.name).then((n) {
        if (!mounted) return;
        setState(() {
          _node = n;
          _missing = n == null;
        });
      });
    }
  }

  @override
  void dispose() {
    if (!widget.tab) stack.remove(widget.name);
    super.dispose();
  }

  void _action(BuildContext context, DcNode n) {
    final key = n.attrs['aria-label'] ?? n.plainText;
    final h = widget.actions?[key];
    if (h != null) h(context);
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
      onHref: widget.onHref ?? dcNavigate,
      onAction: _action,
    );
    return ColoredBox(
      color: bg,
      child: Padding(
        padding: EdgeInsets.only(top: top),
        child: Material(
          type: MaterialType.transparency,
          child: renderer.root(node),
        ),
      ),
    );
  }
}
