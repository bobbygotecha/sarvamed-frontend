import 'package:flutter/material.dart';

import 'dc_node.dart';

/// Generic behaviour for taps in the designs that are not links: switches,
/// chips, pickers and tab strips. The designs only draw one state, so these
/// work by swapping the paint of the tapped element with the paint of its
/// currently selected sibling, or by flipping a switch.

const _paintProps = {
  'background',
  'background-color',
  'color',
  'border',
  'border-color',
  'border-top',
  'border-bottom',
  'border-left',
  'border-right',
  'box-shadow',
  'font-weight',
  'opacity',
  'text-decoration',
};

bool _isTap(DcNode n) =>
    (n.tag == 'a' || n.tag == 'button') && (n.attrs['href'] == null || n.attrs['href'] == '#');

bool _blankText(DcNode n) => n.isText && n.text!.trim().isEmpty;

String _shape(DcNode n) {
  if (n.isText) return '#';
  final b = StringBuffer(n.tag)..write('(');
  for (final c in n.children) {
    if (_blankText(c)) continue;
    b.write(_shape(c));
    b.write(',');
  }
  b.write(')');
  return b.toString();
}

String _paint(DcNode n) {
  final b = StringBuffer();
  void walk(DcNode x) {
    if (x.isText) return;
    for (final k in _paintProps) {
      final v = x.css[k];
      if (v != null) b..write(k)..write('=')..write(v)..write(';');
    }
    b.write('|');
    for (final c in x.children) {
      walk(c);
    }
  }

  walk(n);
  return b.toString();
}

void _swapPaint(DcNode a, DcNode b) {
  if (a.isText || b.isText) return;
  for (final k in _paintProps) {
    final va = a.css[k];
    final vb = b.css[k];
    if (vb == null) {
      a.css.remove(k);
    } else {
      a.css[k] = vb;
    }
    if (va == null) {
      b.css.remove(k);
    } else {
      b.css[k] = va;
    }
  }
  final ka = a.children.where((c) => !_blankText(c)).toList();
  final kb = b.children.where((c) => !_blankText(c)).toList();
  for (var i = 0; i < ka.length && i < kb.length; i++) {
    _swapPaint(ka[i], kb[i]);
  }
}

void _copyPaint(DcNode from, DcNode to) {
  if (from.isText || to.isText) return;
  for (final k in _paintProps) {
    final v = from.css[k];
    if (v == null) {
      to.css.remove(k);
    } else {
      to.css[k] = v;
    }
  }
  final kf = from.children.where((c) => !_blankText(c)).toList();
  final kt = to.children.where((c) => !_blankText(c)).toList();
  for (var i = 0; i < kf.length && i < kt.length; i++) {
    _copyPaint(kf[i], kt[i]);
  }
}

/// Finds a switch inside [n]: a pill with an absolutely placed round knob.
DcNode? _findSwitch(DcNode n) {
  DcNode? hit;
  n.visit((x) {
    if (hit != null || x.isText) return;
    final w = double.tryParse((x.css['width'] ?? '').replaceAll('px', ''));
    final h = double.tryParse((x.css['height'] ?? '').replaceAll('px', ''));
    if (w == null || h == null || w < 30 || w > 60 || h < 18 || h > 36) return;
    if (x.css['position'] != 'relative') return;
    final knob = x.children.where((c) => !c.isText && c.css['position'] == 'absolute').toList();
    if (knob.length == 1 && knob.first.css['border-radius'] == '50%') hit = x;
  });
  return hit;
}

bool dcToggleSwitch(DcNode tapped) {
  final pill = _findSwitch(tapped);
  if (pill == null) return false;
  final knob = pill.children.firstWhere((c) => !c.isText && c.css['position'] == 'absolute');
  final t = knob.css['transform'] ?? 'translateX(0px)';
  final isOn = !t.contains('translateX(0');
  pill.attrs['data-on'] = isOn ? (pill.css['background'] ?? '#193A65') : (pill.attrs['data-on'] ?? '#193A65');
  if (isOn) {
    pill.css['background'] = '#C3CEDD';
    knob.css['transform'] = 'translateX(0px)';
  } else {
    pill.css['background'] = pill.attrs['data-on']!;
    knob.css['transform'] = 'translateX(18px)';
  }
  return true;
}

/// Whether the switch inside [tapped] is on after a tap, or null if none.
bool? dcSwitchState(DcNode tapped) {
  final pill = _findSwitch(tapped);
  if (pill == null) return null;
  final knob = pill.children.firstWhere((c) => !c.isText && c.css['position'] == 'absolute');
  return !(knob.css['transform'] ?? '').contains('translateX(0');
}

/// Chips, pickers and tab strips: makes [tapped] the selected one.
bool dcSelectSibling(DcNode tapped) {
  final parent = tapped.parent;
  if (parent == null) return false;
  final shape = _shape(tapped);
  final group = parent.children.where((c) => !_blankText(c) && _isTap(c) && _shape(c) == shape).toList();
  if (group.length < 2) return false;
  final paints = {for (final g in group) g: _paint(g)};
  final counts = <String, int>{};
  for (final p in paints.values) {
    counts[p] = (counts[p] ?? 0) + 1;
  }
  if (counts.length != 2) return false;
  final mine = paints[tapped]!;
  final otherPaint = counts.keys.firstWhere((k) => k != mine);
  // Single choice: exactly one element wears the odd paint.
  final minority = counts.entries.reduce((a, b) => a.value <= b.value ? a : b);
  if (minority.value == 1 && group.length >= 2) {
    if (mine == minority.key) return true; // already selected
    final selected = group.firstWhere((g) => paints[g] == minority.key);
    _swapPaint(tapped, selected);
    return true;
  }
  // Several can be on at once: flip this one to the other look.
  final partner = group.firstWhere((g) => paints[g] == otherPaint);
  _copyPaint(partner, tapped);
  return true;
}

/// A short message at the bottom of the screen.
void dcToast(BuildContext context, String message) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => Positioned(
      left: 24,
      right: 24,
      bottom: MediaQuery.paddingOf(ctx).bottom + 96,
      child: IgnorePointer(
        child: Material(
          type: MaterialType.transparency,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF10243E),
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [BoxShadow(color: Color(0x3310243E), blurRadius: 18, offset: Offset(0, 8))],
              ),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
  Future<void>.delayed(const Duration(milliseconds: 2200), () {
    if (entry.mounted) entry.remove();
  });
}
