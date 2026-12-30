import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/live_config.dart';
import '../kit/actions.dart' show call;
import '../../core/providers.dart';
import 'order.dart' show orderProvider, orderScreen, reorder;
import 'records.dart';
import 'session.dart';

/// What a `sarvamed://` link from the server (a Swara reply's button) does
/// in the app. Its [type] (`track_order`, `reorder`, `upload_prescription`,
/// `book_lab`, `call_support`, `open_records`, `record.analysed`) decides when the link alone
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
  if (host == 'records' && id != null) return openRecordLink(ref, id, analysis: seg.length > 1 && seg[1] == 'analysis');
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

/// `sarvamed://records/{id}` and `sarvamed://records/{id}/analysis`: the
/// record (or its analysis, once it has been read). Sets the record to show
/// first. Records when it can't be loaded.
Future<String> openRecordLink(WidgetRef ref, String id, {bool analysis = false}) async {
  final HealthRecord rec;
  try {
    final m = await ref.read(apiClientProvider).getMap('/records/$id');
    rec = HealthRecord.fromJson({...m, 'id': m['id'] ?? id});
  } catch (_) {
    return 'Records';
  }
  viewedRecord = rec;
  if (rec.memberId != 0) analysisMemberId = rec.memberId;
  final read = rec.hasResults || rec.analysisStatus == 'done';
  if (analysis && read) return 'Analysis';
  return 'RecordViewer';
}
