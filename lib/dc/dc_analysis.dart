import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../core/api/api_client.dart';
import '../features/anatomy/anatomy_report.dart';
import 'dc_bindings.dart' show dcDataVersion;
import 'dc_node.dart';

/// Which body system the Analysis screen explains (set by tapping an organ).
final ValueNotifier<String?> dcAnalysisSystem = ValueNotifier<String?>(null);

/// Called when an organ on the 3D body is tapped.
void dcAnalysisOrganTapped(String? key) {
  if (key == null) return;
  final r = reportFor(dcAnatomyReport.value, key);
  if (r == null || r.system.isEmpty) return;
  if (dcAnalysisSystem.value == r.system) return;
  dcAnalysisSystem.value = r.system;
  dcDataVersion.value++;
}

class _Pristine {
  _Pristine(this.detail, this.short);
  final DcNode detail;
  final DcNode short;
}

final Expando<_Pristine> _pristine = Expando<_Pristine>('analysis');

const _titles = <String, String>{
  'heart': 'Heart and cholesterol',
  'diabetes': 'Blood sugar',
  'kidney': 'Kidneys',
  'liver': 'Liver',
  'lungs': 'Lungs',
  'thyroid': 'Thyroid',
  'bones': 'Bones and calcium',
  'vitamins': 'Vitamins',
  'blood': 'Blood count',
  'other': 'Other results',
};

/// "Papa" for a father, "Maa" for a mother, otherwise the first name.
String dcMemberName(Map<String, dynamic> m) {
  switch (m['relation']) {
    case 'father':
      return 'Papa';
    case 'mother':
      return 'Maa';
  }
  return '${m['name']}'.split(' ').first;
}

String _initials(String name) {
  final p = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  if (p.isEmpty) return '';
  return (p.first[0] + (p.length > 1 ? p.last[0] : '')).toUpperCase();
}

bool _same(List<OrganReport> a, List<OrganReport> b) =>
    jsonEncode([for (final r in a) r.toJson()]) == jsonEncode([for (final r in b) r.toJson()]);

// --- tree helpers ----------------------------------------------------------

List<DcNode> _els(DcNode n) => [for (final c in n.children) if (!c.isText) c];

DcNode? _find(DcNode n, bool Function(DcNode) test) {
  if (test(n)) return n;
  for (final c in n.children) {
    final r = _find(c, test);
    if (r != null) return r;
  }
  return null;
}

void _setText(DcNode el, String t) {
  for (final c in el.children) {
    if (c.isText) {
      c.orig ??= c.text;
      c.text = t;
      return;
    }
  }
  final n = DcNode.fromJson(t);
  n.parent = el;
  el.children.add(n);
}

DcNode _swapWith(DcNode src, DcNode old) {
  final parent = old.parent!;
  final n = src.deepCopy();
  n.parent = parent;
  parent.children[parent.children.indexOf(old)] = n;
  return n;
}

String _num(num v) => v % 1 == 0 ? '${v.toInt()}' : '$v';

String? _note(String test, List<dynamic> trends) {
  for (final t in trends) {
    final m = Map<String, dynamic>.from(t as Map);
    if (m['testName'] != test) continue;
    final pts = (m['points'] as List? ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    if (pts.length < 2) return null;
    final prev = pts[pts.length - 2], cur = pts.last;
    final a = prev['value'] as num, b = cur['value'] as num;
    final month = DateFormat('MMMM').format(DateTime.parse('${prev['date']}'));
    if (b < a) return 'Down from ${_num(a)} in $month';
    if (b > a) return 'Up from ${_num(a)} in $month';
    return 'Same as in $month';
  }
  return null;
}

/// Fills the Analysis screen from a member's insights and latest report.
Future<void> bindAnalysis(DcNode root, ApiClient api, int memberId) async {
  final member = await api.getMap('/family-members/$memberId');
  final ins = await api.getMap('/family-members/$memberId/insights');
  final recs = await api.getMap('/records', query: {'familyMemberId': '$memberId'});

  dcAnatomyFemale.value = member['gender'] == 'female';
  final report = reportFromInsights(ins);
  if (!_same(report, dcAnatomyReport.value)) dcAnatomyReport.value = report;

  // everything below is synchronous
  final name = dcMemberName(member);
  final systems = [for (final s in (ins['bodySystems'] as List? ?? const [])) Map<String, dynamic>.from(s as Map)];
  final trends = ins['trends'] as List? ?? const [];
  final lab = (recs['items'] as List? ?? const [])
      .map((e) => Map<String, dynamic>.from(e as Map))
      .where((e) => e['type'] == 'lab_report' && e['hasResults'] == true)
      .firstOrNull;

  _keepOnlyCanvas(root);
  _header(root, member, name, lab);
  _chips(root, systems);

  final column = _find(root, (n) => n.tag == 'div' && n.css['margin-top'] == '18px' && _els(n).isNotEmpty && _els(n).first.tag == 'section');
  if (column == null) return;
  final sections = [for (final c in _els(column)) if (c.tag == 'section') c];
  if (sections.length < 2) return;
  _pristine[root] ??= _Pristine(sections[0].deepCopy(), sections[1].deepCopy());
  final pr = _pristine[root]!;

  // which system to explain
  final wanted = dcAnalysisSystem.value;
  String? sys;
  if (wanted != null && report.any((r) => r.system == wanted)) sys = wanted;
  sys ??= (systems.where((s) => s['status'] != 'good').firstOrNull ?? systems.firstOrNull)?['system'] as String?;
  if (sys != null) {
    final entry = report.firstWhere((r) => r.system == sys);
    _detail(_swapWith(pr.detail, sections[0]), sys, entry, trends);
  }
  _short(_swapWith(pr.short, sections[1]), systems, name);

  // The cards, trend chart, next steps and questions below are written for a
  // diabetes and cholesterol report. Papa's report keeps them as designed; for
  // everyone else they are rebuilt from that member's own results.
  final fits = systems.any((s) => s['system'] == 'diabetes');
  final els = _els(column);
  final from = els.indexWhere((e) => identical(e.parent, column) && e.plainText.contains('IN SHORT')) + 1;
  final tail = els.skip(from).toList();
  final pristineTail = _tailPristine[root] ??= [for (final e in tail) e.deepCopy()];
  for (final e in tail) {
    column.children.remove(e);
  }
  final findings = [
    for (final s in systems)
      for (final f in (s['findings'] as List? ?? const [])) Map<String, dynamic>.from(f as Map),
  ];
  for (final t in pristineTail) {
    final e = t.deepCopy();
    e.parent = column;
    column.children.add(e);
    final text = e.plainText;
    if (text.startsWith('This analysis explains')) {
      e.visit((n) {
        if (n.isText && n.text!.contains('Papa’s doctor')) {
          n.orig ??= n.text;
          n.text = n.text!.replaceAll('Papa’s doctor', '$name’s doctor');
        }
      });
    } else if (!fits) {
      if (text == 'All results') {
        if (findings.isEmpty) column.children.remove(e);
      } else if (e.tag == 'div' && e.css['display'] == 'grid') {
        if (findings.isEmpty) {
          column.children.remove(e);
        } else {
          _results(e, findings);
        }
      } else if (text.startsWith('What to do next')) {
        _next(e, findings);
      } else if (text.startsWith('Questions to ask')) {
        if (findings.isEmpty) {
          column.children.remove(e);
        } else {
          _questions(e, findings);
        }
      } else {
        column.children.remove(e); // the HbA1c trend chart
      }
    }
  }
}

final Expando<List<DcNode>> _tailPristine = Expando<List<DcNode>>('analysisTail');

bool _isNormal(Map<String, dynamic> f) => f['flag'] == 'normal';

String _valueUnit(Map<String, dynamic> f) {
  final u = '${f['unit'] ?? ''}'.trim();
  return u.isEmpty ? '${f['value']}' : '${f['value']} $u';
}

void _results(DcNode grid, List<Map<String, dynamic>> fs) {
  final cards = _els(grid);
  if (cards.isEmpty) return;
  final tpl = cards.first;
  grid.children.clear();
  for (final f in fs.take(8)) {
    final c = tpl.deepCopy();
    c.parent = grid;
    c.children.removeWhere((k) => !k.isText && k.css['height'] == '64px'); // the sample bar chart
    final parts = _els(c);
    if (parts.length < 2) continue;
    final head = _els(parts.first);
    if (head.length >= 3) {
      _setText(head[1], '${f['name']}');
      head[2].css['background'] = _isNormal(f) ? '#2F9E6E' : (f['flag'] == 'critical' ? '#C2413B' : '#E58F45');
    }
    final value = _els(parts.last);
    if (value.length >= 2) {
      _setText(value[0], '${f['value']}');
      _setText(value[1], '${f['unit'] ?? ''}');
    }
    grid.children.add(c);
  }
}

void _fillRow(DcNode row, String title, String sub, String action) {
  final parts = _els(row);
  if (parts.length < 3) return;
  final lines = _els(parts[1]);
  if (lines.length >= 2) {
    _setText(lines[0], title);
    _setText(lines[1], sub);
  }
  _setText(parts[2], action);
}

void _next(DcNode sec, List<Map<String, dynamic>> fs) {
  final rows = _els(sec).where((e) => e.tag == 'div').toList();
  if (rows.length < 2) return;
  final firstBad = fs.where((f) => !_isNormal(f)).firstOrNull;
  _fillRow(rows[0], 'Share this with your doctor', 'Bring it to your next visit', 'Book');
  final when = DateFormat('d MMMM yyyy').format(DateTime.now().add(const Duration(days: 90)));
  if (firstBad != null) {
    _fillRow(rows[1], 'Retest ${firstBad['name']} in 3 months', 'Around $when', 'Remind');
  } else {
    _fillRow(rows[1], 'Everything looks fine', 'A yearly check-up is enough', 'Remind');
  }
  for (final r in rows.skip(2)) {
    sec.children.remove(r);
  }
}

void _questions(DcNode sec, List<Map<String, dynamic>> fs) {
  final ol = _els(sec).where((e) => e.tag == 'ol').firstOrNull;
  if (ol == null) return;
  final items = _els(ol);
  final bad = fs.where((f) => !_isNormal(f)).toList();
  final qs = <String>[
    for (final f in bad.take(2)) 'Is my ${f['name']} of ${_valueUnit(f)} something I should act on?',
    if (bad.isNotEmpty) 'What can I change in my daily routine to improve it?',
    'When should I repeat these tests?',
    'Do any of my medicines affect these results?',
  ].take(3).toList();
  for (var i = 0; i < items.length; i++) {
    if (i >= qs.length) {
      ol.children.remove(items[i]);
      continue;
    }
    final li = items[i];
    final num = _els(li).firstOrNull;
    if (num != null) _setText(num, '${i + 1}');
    final t = li.children.where((c) => c.isText && c.text!.trim().isNotEmpty).firstOrNull;
    if (t != null) {
      t.orig ??= t.text;
      t.text = qs[i];
    }
  }
}

void _keepOnlyCanvas(DcNode root) {
  final canvases = <DcNode>[];
  root.visit((n) {
    if (n.tag == 'canvas' && (n.attrs['aria-label'] ?? '').startsWith('Interactive 3D anatomy')) canvases.add(n);
  });
  for (final n in canvases) {
    n.parent?.children.removeWhere((k) => !identical(k, n));
  }
}

void _header(DcNode root, Map<String, dynamic> member, String name, Map<String, dynamic>? lab) {
  final avatar = _find(root, (n) => n.tag == 'span' && n.children.length == 1 && n.children.first.isText && (n.children.first.orig ?? n.children.first.text) == 'RS');
  if (avatar != null) {
    _setText(avatar, _initials('${member['name']}'));
    final row = avatar.parent;
    final text = row?.children.where((c) => c.isText && (c.orig ?? c.text!).contains('·')).firstOrNull;
    if (text != null) {
      text.orig ??= text.text;
      final date = lab == null ? null : DateFormat('d MMM yyyy').format(DateTime.parse('${lab['recordDate']}'));
      text.text = [name, if (lab?['labName'] != null) '${lab!['labName']}', if (date != null) date].join(' · ');
    }
  }
  final h1 = _find(root, (n) => n.tag == 'h1');
  if (h1 != null && lab != null) _setText(h1, '${lab['title']}');
}

void _chips(DcNode root, List<Map<String, dynamic>> systems) {
  var bad = 0, ok = 0;
  for (final s in systems) {
    for (final f in (s['findings'] as List? ?? const [])) {
      if ((f as Map)['flag'] == 'normal') {
        ok++;
      } else {
        bad++;
      }
    }
  }
  root.visit((n) {
    if (n.tag != 'span') return;
    for (final c in n.children) {
      if (!c.isText) continue;
      final t = c.orig ?? c.text!;
      if (RegExp(r'^\d+ need attention$').hasMatch(t.trim())) {
        c.orig ??= c.text;
        c.text = bad == 1 ? '1 needs attention' : '$bad need attention';
      } else if (RegExp(r'^\d+ normal$').hasMatch(t.trim())) {
        c.orig ??= c.text;
        c.text = '$ok normal';
      }
    }
  });
}

void _detail(DcNode sec, String sys, OrganReport entry, List<dynamic> trends) {
  final kids = _els(sec); // h2, gauge, rows, p, ul
  if (kids.length < 5) return;
  final h2 = kids[0], gauge = kids[1], rows = kids[2], p = kids[3], ul = kids[4];
  _setText(h2, _titles[sys] ?? entry.label);
  final isHeart = sys == 'heart';
  if (!isHeart) {
    sec.children.remove(gauge);
    sec.children.remove(ul);
    _setText(p, entry.findings.isEmpty ? 'No ${entry.label.toLowerCase()} results yet. A test would show here.' : (entry.headline ?? ''));
  }
  final tpl = _els(rows);
  if (tpl.length < 2) return;
  final bad = tpl[0], ok = tpl[1];
  rows.children.clear();
  if (entry.findings.isEmpty) {
    sec.children.remove(rows);
    return;
  }
  for (final f in entry.findings) {
    final normal = f.flag == 'normal';
    final row = (normal ? ok : bad).deepCopy();
    row.parent = rows;
    final parts = _els(row); // wrap, value, chip
    final wrap = _els(parts[0]);
    _setText(wrap[0], f.name);
    if (wrap.length > 1) {
      final note = normal ? null : _note(f.name, trends);
      if (note == null) {
        parts[0].children.remove(wrap[1]);
      } else {
        _setText(wrap[1], note);
      }
    }
    _setText(parts[1], f.unit.isEmpty ? f.value : '${f.value} ${f.unit}');
    _setText(parts[2], normal ? 'Normal' : (f.flag == 'critical' ? 'Critical' : 'Attention'));
    rows.children.add(row);
  }
}

void _short(DcNode sec, List<Map<String, dynamic>> systems, String name) {
  final p = _els(sec).where((e) => e.tag == 'p').firstOrNull;
  if (p == null) return;
  final boldTpl = _els(p).where((e) => e.tag == 'b').firstOrNull;
  final good = [for (final s in systems) if (s['status'] == 'good') '${s['headline']}'];
  final watch = [for (final s in systems) if (s['status'] != 'good') '${s['headline']}'];
  final critical = systems.any((s) => s['status'] == 'critical');
  p.children.clear();
  void text(String t) {
    final n = DcNode.fromJson(t);
    n.parent = p;
    p.children.add(n);
  }

  void bold(String t) {
    if (boldTpl == null) {
      text(t);
      return;
    }
    final b = boldTpl.deepCopy();
    b.parent = p;
    _setText(b, t);
    p.children.add(b);
  }

  for (final g in good) {
    text('$g. ');
  }
  for (final w in watch) {
    bold(w);
    text('. ');
  }
  text(critical ? 'Please talk to a doctor soon.' : 'Nothing urgent. Worth discussing at $name’s next check-up.');
}
