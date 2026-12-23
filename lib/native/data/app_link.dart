import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/live_config.dart';
import '../kit/actions.dart' show call;
import 'order.dart' show orderProvider, orderScreen, reorder;
import 'session.dart';

/// What a `sarvamed://` link from the server (a Swara reply's button) does
/// in the app. Its [type] (`track_order`, `reorder`, `upload_prescription`,
/// `book_lab`, `call_support`, `open_records`) decides when the link alone
/// doesn't. Order links set [lastOrderId] first; a reorder fills the cart
/// first. Returns the screen to open next, or null when there is none (a
/// phone call, a reorder that found nothing, an unknown link).
Future<String?> resolveAppLink(BuildContext context, WidgetRef ref, {String? link, String? type}) async {
  final u = link == null || link.isEmpty ? null : Uri.tryParse(link);
  final host = u?.host ?? '';
  final seg = [for (final s in u?.pathSegments ?? const <String>[]) if (s.isNotEmpty) s];
  final id = seg.firstOrNull;
  final kind = type ?? '';

  if (kind == 'call_support' || host == 'support' || host == 'call-support') {
    final phone = '${liveConfigOf(context).support?['phone'] ?? ''}';
    if (phone.isNotEmpty) {
      await call(phone);
      return null;
    }
    return 'Help';
  }
  if (kind == 'reorder' || host == 'reorder') {
    if (id == null) return 'Orders';
    return await reorder(context, ref, id) ? 'RxCart' : null;
  }
  if (host == 'order' || host == 'orders' || kind == 'track_order') {
    if (id == null) return 'Orders';
    lastOrderId = id;
    if (kind != 'track_order') return 'OrderDetail';
    // Where the order stands picks the screen.
    try {
      return orderScreen((await ref.read(orderProvider(id).future)).status);
    } catch (_) {
      return 'OrderDetail';
    }
  }
  if (kind == 'upload_prescription' || host == 'upload' || host == 'prescription' || host == 'rx-upload') return 'RxUpload';
  if (kind == 'book_lab' || host == 'labs' || host == 'lab' || host == 'lab-bookings') return 'LabHome';
  if (kind == 'open_records' || host == 'records') return 'Records';
  return switch (host) {
    'doses' || 'medications' => 'DoseTracker',
    'refill' => 'Refill',
    'cart' => 'RxCart',
    'doctors' => 'DocList',
    'consultations' => 'Consults',
    'wallet' => 'Wallet',
    'analysis' => 'Analysis',
    'help' => 'Help',
    _ => null,
  };
}
