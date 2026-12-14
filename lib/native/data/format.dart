import '../../core/i18n.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String shortDate(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  return '${d.day.toString().padLeft(2, '0')} ${tr(_months[d.month - 1])}';
}

String initials(String name) {
  final p = name.split(' ').where((e) => e.isNotEmpty).toList();
  if (p.isEmpty) return '';
  return (p.first[0] + (p.length > 1 ? p.last[0] : '')).toUpperCase();
}

/// "For You", "For Papa", "For Maa", else "For Riya". The relation comes from
/// the order's patient; the names are only for sample data without one.
String whoLabel(String name, [String? relation]) {
  switch (relation) {
    case 'self':
      return 'For You';
    case 'father':
      return 'For Papa';
    case 'mother':
      return 'For Maa';
  }
  if (relation == null || relation.isEmpty) {
    if (name == 'Ananya Sharma') return 'For You';
    if (name == 'Rajesh Sharma') return 'For Papa';
    if (name == 'Sunita Sharma') return 'For Maa';
  }
  return 'For ${name.split(' ').first}';
}

String rupees(Object? amount) {
  final v = double.tryParse('$amount') ?? 0;
  final whole = v.truncate();
  final frac = v - whole;
  var s = whole.toString();
  if (s.length > 3) {
    final head = s.substring(0, s.length - 3);
    final tail = s.substring(s.length - 3);
    final parts = <String>[];
    var h = head;
    while (h.length > 2) {
      parts.insert(0, h.substring(h.length - 2));
      h = h.substring(0, h.length - 2);
    }
    if (h.isNotEmpty) parts.insert(0, h);
    s = '${parts.join(',')},$tail';
  }
  if (frac.abs() > 0.004) s = '$s.${(frac * 100).round().toString().padLeft(2, '0')}';
  return '₹$s';
}
