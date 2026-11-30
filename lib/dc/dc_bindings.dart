import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../core/data/api_exception.dart';
import '../core/providers.dart';
import 'dc_interact.dart';
import 'dc_node.dart';

/// Bumped whenever something the screens show has changed on the server, so
/// every open screen reads it again.
final ValueNotifier<int> dcDataVersion = ValueNotifier<int>(0);

/// The order the person has just placed, for the screens that follow.
String? dcLastOrderId;

/// What a binding can see and do.
class DcCtx {
  DcCtx(this.context, this.screen, this.root, this.api);
  final BuildContext context;
  final String screen;
  final DcNode root;
  final ApiClient api;
  final Map<String, Object?> memo = {};

  void toast(String m) => dcToast(context, m);
  void back() => Navigator.of(context, rootNavigator: true).maybePop();
  void changed() => dcDataVersion.value++;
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

/// Replaces the design's sample text with live text. Matching uses the
/// original text, so replacing twice always works.
void dcReplace(DcNode root, Map<String, String> map) {
  root.visit((n) {
    if (!n.isText) return;
    final cur = (n.orig ?? n.text!).trim();
    final to = map[cur];
    if (to == null) return;
    n.orig ??= n.text;
    final lead = n.text!.substring(0, n.text!.length - n.text!.trimLeft().length);
    final trail = n.text!.substring(n.text!.trimRight().length);
    n.text = '$lead$to$trail';
  });
}

DcNode? _rowOf(DcNode n) {
  DcNode? cur = n;
  while (cur != null && cur.parent != null) {
    final p = cur.parent!;
    final same = p.children.where((c) => !c.isText && c.tag == cur!.tag && c.children.length == cur.children.length).length;
    if (same >= 2 && cur != n) return cur;
    cur = p;
  }
  return null;
}

void _removeRow(DcNode n) {
  final row = _rowOf(n);
  if (row == null) return;
  row.parent!.children.remove(row);
}

String _label(DcNode n) => n.attrs['aria-label'] ?? n.plainText;

/// Loads live values into a screen.
Future<void> dcBindLoad(DcCtx c) async {
  try {
    switch (c.screen) {
      case 'Wallet':
      case 'WalletAdd':
      case 'Account':
      case 'RxCart':
        final w = await c.api.getMap('/wallet');
        final total = rupees(w['balance']);
        final cash = rupees(w['cash']);
        final rew = rupees(w['rewards']);
        dcReplace(c.root, {
          '₹420': total,
          '₹252': cash,
          '₹168': rew,
          'Cash ₹252 · Rewards ₹168': 'Cash $cash · Rewards $rew',
          'On. Up to ₹420 comes off your next order': 'On. Up to $total comes off your next order',
        });
        break;
      case 'Orders':
        await _bindOrders(c);
        break;
      case 'RxPlaced':
      case 'RxTrack':
        final id = dcLastOrderId;
        if (id != null) {
          final o = await c.api.getMap('/orders/$id');
          final amt = rupees((o['amounts'] as Map)['total']);
          dcReplace(c.root, {
            'Order #SM-482913': 'Order #$id',
            '3 medicines · ₹590 paid': '${(o['items'] as List).length} medicines · $amt paid',
          });
        }
        break;
      case 'RxOnTheWay':
      case 'RxDelivered':
        final id2 = dcLastOrderId;
        if (id2 != null) {
          final st = c.screen == 'RxDelivered' ? 'delivered' : 'out_for_delivery';
          await c.api.send('POST', '/_sim/orders/$id2/status', body: {'status': st});
        }
        break;
      case 'FamilyHub':
      case 'DoseTracker':
        final d = await c.api.getMap('/doses');
        final doses = List<Map<String, dynamic>>.from((d['doses'] as List).map((e) => Map<String, dynamic>.from(e as Map)));
        final left = doses.where((e) => e['status'] == 'pending' || e['status'] == 'snoozed').toList();
        final map = <String, String>{};
        if (left.isEmpty) {
          map['1 of 3 doses left today'] = 'All 3 doses done today';
          map['Next: Atorvastatin at 9:30 PM'] = 'Nothing else due today';
          map['Due'] = 'Taken';
        }
        dcReplace(c.root, map);
        break;
    }
  } on ApiException {
    // keep the design's own sample values
  }
}

/// Runs the action behind a tap. Returns true when it handled it.
Future<bool> dcBindAction(DcCtx c, DcNode n) async {
  final label = _label(n);
  final low = label.toLowerCase();
  try {
    switch (c.screen) {
      case 'WalletAdd':
        if (label.startsWith('+ ₹')) {
          final amt = label.replaceAll(RegExp(r'[^0-9]'), '');
          c.memo['amount'] = amt;
          dcReplace(c.root, {'Add ₹500 with GPay': 'Add ${rupees(amt)} with GPay'});
          dcSelectSibling(n);
          return true;
        }
        if (label.startsWith('Add ₹')) {
          final amt = c.memo['amount'] ?? label.replaceAll(RegExp(r'[^0-9]'), '');
          await c.api.send('POST', '/wallet/topup', body: {'amount': amt, 'method': 'GPay'});
          c.changed();
          c.toast('${rupees(amt)} added to your wallet');
          c.back();
          return true;
        }
        break;
      case 'DoseTracker':
        if (label == 'I took it') {
          await c.api.send('POST', '/doses/3/taken');
          c.changed();
          c.toast('Marked as taken');
          c.back();
          return true;
        }
        if (label == 'Skip') {
          await c.api.send('POST', '/doses/3/skipped', body: {});
          c.changed();
          c.toast('Skipped this dose');
          c.back();
          return true;
        }
        if (label == 'Snooze') {
          await c.api.send('POST', '/doses/3/snooze', body: {'minutes': 10});
          c.changed();
          c.toast('We’ll remind you in 10 minutes');
          c.back();
          return true;
        }
        break;
      case 'MissedDose':
        if (label == 'He’s taken it') {
          await c.api.send('POST', '/doses/3/taken');
          c.changed();
          c.toast('Marked as taken');
          c.back();
          return true;
        }
        if (label == 'Remind him again') {
          c.toast('Reminder sent to Papa');
          return true;
        }
        break;
      case 'Notifications':
        if (label == 'Mark all read') {
          await c.api.send('POST', '/notifications/read-all');
          c.changed();
          c.toast('All caught up');
          return true;
        }
        break;
      case 'Addresses':
        if (label == 'Set as default') {
          await c.api.send('POST', '/addresses/2/default');
          c.toast('Default address updated');
          return true;
        }
        if (label.startsWith('Delete ')) {
          _removeRow(n);
          c.toast('Address deleted');
          return true;
        }
        break;
      case 'Payments':
        if (label.startsWith('Remove ')) {
          _removeRow(n);
          c.toast('Removed');
          return true;
        }
        break;
      case 'Referral':
        if (label == 'Copy') {
          await Clipboard.setData(const ClipboardData(text: 'ANANYA100'));
          c.toast('Code copied');
          return true;
        }
        if (label == 'Remind' || label == 'Resend') {
          c.toast('Reminder sent');
          return true;
        }
        break;
      case 'Privacy':
        if (label.startsWith('Download my data')) {
          c.toast('We’ll email you a copy within a day');
          return true;
        }
        break;
      case 'Offline':
        if (label == 'Try again') {
          c.back();
          return true;
        }
        break;
      case 'RxDelivered':
        final m = RegExp(r'^(\d) stars?$').firstMatch(label);
        if (m != null) {
          _setStars(n, int.parse(m.group(1)!));
          return true;
        }
        break;
    }
  } on ApiException catch (e) {
    c.toast(friendlyError(e));
    return true;
  }
  if (low.contains('download') || low.contains('save pdf')) {
    c.toast('Saved to your phone');
    return true;
  }
  if (low == 'share' || low.startsWith('share ')) {
    c.toast('Link copied');
    return true;
  }
  if (low.contains('add to calendar')) {
    c.toast('Added to your calendar');
    return true;
  }
  return false;
}

void _setStars(DcNode tapped, int n) {
  final p = tapped.parent;
  if (p == null) return;
  final stars = p.children.where((c) => !c.isText && (c.attrs['aria-label'] ?? '').contains('star')).toList();
  if (stars.length < 2) return;
  final onNode = stars.first;
  final offNode = stars.last;
  if (onNode == offNode) return;
  final onCss = Map<String, String>.of(onNode.css);
  final offCss = Map<String, String>.of(offNode.css);
  void paint(DcNode s, Map<String, String> from, Map<String, String> to) {
    for (final k in ['color', 'background', 'border', 'box-shadow', 'opacity']) {
      final v = from[k];
      if (v == null) {
        s.css.remove(k);
      } else {
        s.css[k] = v;
      }
    }
    for (var i = 0; i < s.children.length; i++) {
      final ch = s.children[i];
      if (ch.isText) continue;
      for (final k in ['color', 'fill', 'stroke']) {
        final v = from[k];
        if (v != null) ch.css[k] = v;
      }
    }
  }

  for (var i = 0; i < stars.length; i++) {
    paint(stars[i], i < n ? onCss : offCss, i < n ? offCss : onCss);
  }
}

/// Convenience for screens that only need the container.
ApiClient dcApi(BuildContext context) => ProviderScope.containerOf(context).read(apiClientProvider);

final Expando<DcNode> _templates = Expando<DcNode>();

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _shortDate(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  return '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]}';
}

String _initials(String name) {
  final p = name.split(' ').where((e) => e.isNotEmpty).toList();
  if (p.isEmpty) return '';
  return (p.first[0] + (p.length > 1 ? p.last[0] : '')).toUpperCase();
}

String _whoLabel(String name) {
  if (name == 'Ananya Sharma') return 'For You';
  if (name == 'Rajesh Sharma') return 'For Papa';
  if (name == 'Sunita Sharma') return 'For Maa';
  return 'For ${name.split(' ').first}';
}

/// Rebuilds the past-orders list from the orders the API returns, using the
/// design's own card as the template for every row.
Future<void> _bindOrders(DcCtx c) async {
  final list = await c.api.getMap('/orders');
  final past = [
    for (final o in List<Map<String, dynamic>>.from((list['items'] as List).map((e) => Map<String, dynamic>.from(e as Map))))
      if (o['status'] == 'delivered' || o['status'] == 'cancelled') o,
  ];
  DcNode? seed;
  c.root.visit((n) {
    if (seed == null && n.isText && (n.orig ?? n.text!).contains('#SM-471120')) seed = n;
  });
  final probe = seed;
  if (probe == null) return;
  final card = _rowOf(probe);
  final parent = card?.parent;
  if (card == null || parent == null) return;
  final tpl = _templates[parent] ??= card.deepCopy();
  parent.children.removeWhere((k) => !k.isText && k.tag == tpl.tag && k.children.length == tpl.children.length);
  final detail = <String, Map<String, dynamic>>{};
  for (final o in past) {
    detail['${o['publicId']}'] = Map<String, dynamic>.from(await c.api.getMap('/orders/${o['publicId']}'));
  }
  for (final o in past) {
    final d = detail['${o['publicId']}']!;
    final names = [for (final it in d['items'] as List) '${(it as Map)['medicineName']}'];
    final line = names.length <= 2 ? names.join(', ') : '${names.first} + ${names.length - 1} more';
    final who = '${(d['patient'] as Map)['name']}';
    final when = o['status'] == 'cancelled' ? 'Cancelled' : 'Delivered';
    final row = tpl.deepCopy();
    dcReplace(row, {
      'For Maa': _whoLabel(who),
      'SS': _initials(who),
      '#SM-471120 · Delivered 18 Nov': '#${o['publicId']} · $when ${_shortDate('${o['updatedAt']}')}',
      '₹312': rupees(o['total']),
      'Calcium + Vitamin D3, Shelcal 500': line,
    });
    row.parent = parent;
    parent.children.add(row);
  }
  dcReplace(c.root, {'PAST ORDERS · 3': 'PAST ORDERS · ${past.length}'});
  final active = [
    for (final o in (list['items'] as List)) if (!['delivered', 'cancelled', 'rejected', 'declined'].contains((o as Map)['status'])) Map<String, dynamic>.from(o),
  ];
  if (active.isNotEmpty) {
    final a = active.first;
    final d = await c.api.getMap('/orders/${a['publicId']}');
    final names = [for (final it in d['items'] as List) '${(it as Map)['medicineName']}'.replaceAll(RegExp(r' \d+ ?mg.*'), '')];
    dcReplace(c.root, {
      '#SM-482913': '#${a['publicId']}',
      'ON THE WAY': a['status'] == 'out_for_delivery' ? 'ON THE WAY' : 'PACKING',
      'For Papa · Telmisartan, Metformin, Atorvastatin': '${_whoLabel('${a['patientName']}')} · ${names.join(', ')}',
      'ACTIVE · 1': 'ACTIVE · ${active.length}',
    });
  }
}

/// Runs just before a link is followed, so the step a link stands for
/// (placing an order, starting a refill) really happens in the API.
Future<void> dcBindHref(DcCtx c, String href) async {
  final target = href.split('/').last.replaceAll('.dc.html', '');
  try {
    if (target == 'RxPaying') {
      final cart = switch (c.screen) {
        'RxCart' => {1: 2, 2: 3, 3: 2},
        'Refill' => {1: 1, 2: 2},
        'OrderDetail' => {4: 2},
        _ => null,
      };
      if (cart != null) {
        await c.api.send('DELETE', '/cart');
        for (final e in cart.entries) {
          await c.api.send('PUT', '/cart/items/${e.key}', body: {'qty': e.value});
        }
      }
    } else if (target == 'RxPlaced' && c.screen == 'RxPaying') {
      final o = await c.api.send('POST', '/orders/from-cart', body: {'paymentMethod': 'upi'}) as Map;
      dcLastOrderId = '${o['publicId']}';
      c.changed();
    }
  } on ApiException {
    // go on to the next screen; the design has no error state for this step
  }
}
