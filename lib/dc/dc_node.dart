import 'css.dart';

/// One element (or text run) of a converted design screen.
class DcNode {
  DcNode._(this.tag, this.css, this.attrs, this.children, this.text, this.svg);

  final String tag;
  final Map<String, String> css;
  final Map<String, String> attrs;
  final List<DcNode> children;
  final String? text;
  final String? svg;

  bool get isText => text != null;

  factory DcNode.fromJson(Object? j) {
    if (j is String) {
      return DcNode._('#text', const {}, const {}, const [], j, null);
    }
    final m = j as Map<String, dynamic>;
    final tag = m['t'] as String;
    final css = parseCss((m['s'] as String?) ?? '');
    final attrs = <String, String>{};
    final a = m['a'];
    if (a is Map) {
      a.forEach((k, v) => attrs[k.toString()] = v.toString());
    }
    final kids = <DcNode>[];
    final c = m['c'];
    if (c is List) {
      for (final e in c) {
        kids.add(DcNode.fromJson(e));
      }
    }
    return DcNode._(tag, css, attrs, kids, null, m['x'] as String?);
  }

  /// All text below this node, whitespace collapsed.
  String get plainText {
    if (isText) return text!;
    final b = StringBuffer();
    for (final c in children) {
      b.write(c.plainText);
    }
    return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
