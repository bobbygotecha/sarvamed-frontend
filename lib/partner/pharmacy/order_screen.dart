import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/device/media.dart';
import '../../core/device/upload.dart';
import '../../core/providers.dart';
import '../../native/kit/actions.dart';
import '../../native/kit/fields.dart';
import '../../native/kit/kit.dart';
import '../order_alert.dart';
import '../partner_layout.dart';
import '../partner_providers.dart';
import 'invoice_upload.dart';
import 'packing_slip.dart';
import 'pharmacy_home.dart' show initialsOf, statusColors;
import 'pharmacy_data.dart';
import 'quote_editor.dart';
import 'rx_viewer.dart';
import 'store_session.dart';

/// One order, with the next step the store can take.
class StoreOrderScreen extends ConsumerStatefulWidget {
  const StoreOrderScreen({super.key, required this.orderId, this.embedded = false, this.onClose});
  final String orderId;

  /// Shown beside the queue (wide screens): no back arrow, a close button.
  final bool embedded;
  final VoidCallback? onClose;

  @override
  ConsumerState<StoreOrderScreen> createState() => _StoreOrderScreenState();
}

class _StoreOrderScreenState extends ConsumerState<StoreOrderScreen> {
  bool _busy = false;

  PharmacyRepo get _repo => ref.read(pharmacyRepoProvider);

  @override
  void initState() {
    super.initState();
    // Opening an order stops an alert that repeats until opened.
    ref.read(orderAlertProvider).stop();
  }

  void _reload() {
    ref.invalidate(storeOrderProvider(widget.orderId));
    ref.invalidate(storeQueueProvider);
  }

  /// Runs a step, shows what went wrong, and reloads the order.
  Future<bool> _step(Future<void> Function() fn, {String? done}) async {
    if (_busy) return false;
    setState(() => _busy = true);
    try {
      await fn();
      if (mounted && done != null) toast(context, tr(done));
      return true;
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
      return false;
    } finally {
      _reload();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(partnerEventsProvider, (_, next) {
      final e = next.valueOrNull;
      if (e?.orderId != widget.orderId) return;
      _reload();
    });
    final value = ref.watch(storeOrderProvider(widget.orderId));
    final o = value.valueOrNull;
    final close = widget.embedded && widget.onClose != null
        ? Tooltip(
            message: tr('Close'),
            child: Tap(
              scale: 0.92,
              label: 'Close',
              onTap: widget.onClose,
              child: const LiquidGlass(width: 44, height: 44, shape: BoxShape.circle, child: Icon(Icons.close_rounded, size: 21, color: kInk)),
            ),
          )
        : null;
    final header = TopBar(
      title: o == null ? 'Order' : tr('Order #{0}').replaceAll('{0}', o.shortId),
      titleSize: 19,
      sub: o == null ? null : _placed(o),
      back: !widget.embedded,
      actions: [
        if (o != null && _callable(o))
          Tooltip(
            message: tr('Call'),
            child: Tap(
              scale: 0.92,
              label: 'Call',
              onTap: () => _callMenu(o),
              child: const LiquidGlass(width: 44, height: 44, shape: BoxShape.circle, child: Icon(Icons.call_outlined, size: 20, color: kSapphire)),
            ),
          ),
        if (close != null) close,
      ],
    );
    if (o == null) {
      return NScreen(
        headerHeight: 84,
        header: header,
        slivers: [
          box(value.hasError ? LoadError(value.error, onRetry: _reload) : const SkeletonCard(lines: 5), t: 4),
        ],
      );
    }
    final (primary, rest) = _actions(o);
    return NScreen(
      headerHeight: 84,
      header: header,
      onRefresh: () => ref.refresh(storeOrderProvider(widget.orderId).future),
      bottom: primary == null ? null : SheetBar(child: primary),
      slivers: [
        box(
          PartnerWidth(
            child: VStack(gap: 16, [
              if (value.hasError)
                const _Banner(icon: Icons.cloud_off_rounded, color: kAmber, bg: kAmberTint, text: 'Couldn’t refresh. Showing the last copy of this order.'),
              if (o.riderDeclined) _DeclineBanner(order: o),
              if (o.deliveryFailed) _FailedBanner(order: o),
              if (o.proofPending) _ProofCard(order: o),
              _StatusCard(order: o, now: ref.watch(clockProvider)()),
              _Summary(order: o),
              if (o.fileCount > 0 || o.readSummary.isNotEmpty) _Prescription(order: o),
              if (o.items.isNotEmpty) _Items(order: o),
              if (o.sealCode.isNotEmpty && (o.status == 'packed' || o.status == 'out_for_delivery')) _SealCode(code: o.sealCode),
              ...rest,
            ]),
          ),
          t: 4,
        ),
      ],
    );
  }

  /// "Placed 10:02 · New", under the title.
  String _placed(StoreOrder o) {
    final c = o.createdAt;
    final status = tr(statusLabel(o.status));
    return c == null ? status : '${tr('Placed {0}').replaceAll('{0}', _time(c))} · $status';
  }

  /// The main step (in the bar at the bottom, as the customer's order page
  /// has it) and what goes under the cards: notes, other steps, invoice and
  /// cancel.
  (Widget?, List<Widget>) _actions(StoreOrder o) {
    Widget? primary;
    final out = <Widget>[];
    void note(String text, {IconData icon = Icons.info_outline_rounded, Color bg = kBlueTint, Color fg = kSapphire}) => out.add(Card2(
          color: bg,
          shadow: null,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 20, color: fg),
            const SizedBox(width: 10),
            Expanded(child: T(text, size: 14, lh: 1.45, color: kInk2)),
          ]),
        ));
    void lead(String label, VoidCallback onTap) => primary = PrimaryButton(label, loading: _busy, onTap: onTap);
    void second(String label, VoidCallback onTap, {Color color = kSapphire}) => out.add(SecondaryButton(label, color: color, onTap: onTap));
    void waiting() => note(_waitingText(o), icon: Icons.hourglass_top_rounded, bg: kAmberTint, fg: kAmber);

    if (o.proofPending) {
      lead('Approve delivery', () => _approveProof(o));
      second('Reject proof', () => _rejectProof(o), color: kRed);
    }
    switch (o.status) {
      case 'uploaded':
        lead('Verify prescription', () => _verify(o));
        second('Reject', () => _reject(o), color: kRed);
      case 'verified':
        if (o.pharmacistName.isNotEmpty) {
          note(tr('Verified by {0} ({1})').replaceAll('{0}', o.pharmacistName).replaceAll('{1}', o.pharmacistRegNo),
              icon: Icons.verified_outlined, bg: kGreenTint, fg: kGreen);
        }
        lead('Send prices', () => _quote(o));
      case 'quoted':
        note(o.quoteExpiresAt == null
            ? 'Waiting for the customer to approve the prices.'
            : tr('Waiting for the customer to approve the prices. The quote closes at {0}.').replaceAll('{0}', _time(o.quoteExpiresAt!)),
            icon: Icons.hourglass_top_rounded, bg: kAmberTint, fg: kAmber);
        second('Change prices', () => _quote(o));
      case 'approved' when !o.isCash:
        note('The customer approved. Waiting for the online payment.', icon: Icons.hourglass_top_rounded, bg: kAmberTint, fg: kAmber);
      case 'approved' || 'paid':
        note(o.isCash ? 'Cash on delivery: the rider collects the money.' : 'Paid online.',
            icon: o.isCash ? Icons.payments_outlined : Icons.check_circle_outline_rounded, bg: o.isCash ? kAmberTint : kGreenTint, fg: o.isCash ? kAmber : kGreen);
        if (o.waitingForRider) waiting();
        if (o.riderDeclined) {
          // The rider said no: finding another comes first.
          lead('Assign another rider', () => _assign(o));
          second('Pack order', () => _pack(o));
        } else {
          lead('Pack order', () => _pack(o));
          second(o.hasPartner ? 'Change rider' : 'Assign rider', () => _assign(o));
        }
      case 'packed':
        if (o.waitingForRider) {
          waiting();
        } else if (o.hasPartner && !o.riderDeclined) {
          note(tr('{0} will pick this up. Check the seal code with the rider.').replaceAll('{0}', o.partnerName), icon: Icons.two_wheeler_rounded);
        }
        if (o.riderDeclined) {
          lead('Assign another rider', () => _assign(o));
        } else if (o.hasPartner) {
          second('Change rider', () => _assign(o));
        } else {
          lead('Assign rider', () => _assign(o));
        }
      case 'out_for_delivery':
        if (!o.proofPending) {
          note(tr('{0} is delivering this order.').replaceAll('{0}', o.partnerName.isEmpty ? tr('The rider') : o.partnerName), icon: Icons.two_wheeler_rounded);
        }
        if ('${o.raw['proofRejectedNote'] ?? ''}'.isNotEmpty) {
          note(tr('You rejected the rider’s proof: {0}').replaceAll('{0}', '${o.raw['proofRejectedNote']}'),
              icon: Icons.block_rounded, bg: kAmberTint, fg: kAmber);
        }
      case 'delivery_failed':
        lead('Try delivery again', () => _reattempt(o));
      case 'rejected':
        // The store's note (a ready note reads the same in every language), else the reason.
        final rejectNote = o.rejectNote.trim();
        final reason = rejectNote.isNotEmpty
            ? trMessage(rejectNote)
            : tr(rejectReasons.firstWhere((r) => r.$1 == o.rejectCode, orElse: () => ('', 'Other reason')).$2);
        note(tr('Rejected: {0}').replaceAll('{0}', reason), icon: Icons.block_rounded, bg: kRedTint, fg: kRed);
      case 'cancelled' || 'declined':
        if (o.cancelledReason.isNotEmpty) note(o.cancelledReason, icon: Icons.block_rounded, bg: kRedTint, fg: kRed);
    }

    // The slip goes in the bag once it is packed or a rider has it.
    const slipStatuses = {'packed', 'out_for_delivery', 'delivery_failed'};
    if (slipStatuses.contains(o.status) || (o.hasPartner && const {'approved', 'paid'}.contains(o.status))) {
      out.add(SecondaryButton('Packing slip',
          icon: const Icon(Icons.receipt_long_outlined, color: kSapphire, size: 20), onTap: () => openPackingSlip(context, o.id, store: _storeName())));
    }
    const invoiceStatuses = {'approved', 'paid', 'packed', 'out_for_delivery', 'delivered'};
    if (invoiceStatuses.contains(o.status)) {
      second(o.hasInvoice ? 'Open invoice' : 'Upload invoice', () => o.hasInvoice ? _openInvoice(o) : _uploadInvoice(o));
    }
    const cancellable = {'uploaded', 'verified', 'quoted', 'approved', 'paid', 'packed', 'out_for_delivery', 'delivery_failed'};
    if (cancellable.contains(o.status)) {
      out.add(Center(child: LinkButton('Cancel order', color: kRed, onTap: () => _cancel(o))));
    }
    return (primary, out);
  }

  static String _waitingText(StoreOrder o) => tr('Waiting for {0} to accept. If they decline, you can assign another rider.')
      .replaceAll('{0}', o.partnerName.isEmpty ? tr('the rider') : o.partnerName);

  static String _time(DateTime t) {
    final l = t.toLocal();
    return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  String _storeName() => '${ref.read(storeSettingsProvider).valueOrNull?['name'] ?? ''}';

  /// Calls go through SarvaMed (the numbers stay hidden), unless the
  /// server has no calling set up: then the customer's own number, if the
  /// order has it.
  bool _callable(StoreOrder o) => !ref.watch(maskedCallingOffProvider) || o.customerMobile.isNotEmpty;

  Future<void> _callMenu(StoreOrder o) async {
    if (ref.read(maskedCallingOffProvider)) {
      if (o.customerMobile.isNotEmpty) await call(o.customerMobile);
      return;
    }
    final to = await showAppSheet<String>(
      context,
      title: 'Call',
      subtitle: 'Calls go through SarvaMed, so numbers stay private.',
      builder: (c, sc) => SheetList(controller: sc, padding: sheetPad(c, top: 4), children: [
        NGroup(inset: 16, [
          NRow(
            leading: const _Tile(Icons.person_outline_rounded),
            title: 'Call customer',
            sub: o.customerName.isEmpty ? null : o.customerName,
            onTap: () => Navigator.of(c).pop('customer'),
          ),
          if (o.hasPartner)
            NRow(
              leading: const _Tile(Icons.two_wheeler_rounded),
              title: 'Call rider',
              sub: o.partnerName.isEmpty ? null : o.partnerName,
              onTap: () => Navigator.of(c).pop('rider'),
            ),
        ]),
      ]),
    );
    if (to != null) await _maskedCall(o, to);
  }

  Future<void> _maskedCall(StoreOrder o, String to) async {
    try {
      final r = await _repo.call(o.id, to);
      if (r.bridge) {
        await call(r.number);
      } else if (mounted) {
        toast(context, 'We’re calling you now. Pick up to be connected.');
      }
    } catch (e) {
      if (e is ApiException && (e.code == 'calling_not_configured' || (e.status == 404 && e.code == 'not_found'))) {
        ref.read(maskedCallingOffProvider.notifier).state = true;
        if (mounted) toast(context, 'Calling through SarvaMed isn’t set up yet.');
        return;
      }
      if (mounted) toast(context, callErrorText(e));
    }
  }

  Future<void> _reattempt(StoreOrder o) async {
    if (!await confirm(context, 'Try delivery again?', 'The rider takes the order out again. Call the customer first if you can.', ok: 'Try again')) {
      return;
    }
    await _step(() => _repo.reattempt(o.id), done: 'Sent out again');
  }

  /// Proof steps: nothing waiting any more (someone else checked it) is not
  /// an error worth more than a line.
  Future<void> _proofStep(Future<void> Function() fn, String done) async {
    await _step(() async {
      try {
        await fn();
      } on ApiException catch (e) {
        if (e.code != 'no_proof_pending') rethrow;
        if (mounted) toast(context, 'This proof was already checked.');
      }
    }, done: done);
  }

  Future<void> _approveProof(StoreOrder o) async {
    if (!await confirm(context, 'Approve this delivery?', 'The order is marked delivered.', ok: 'Approve')) return;
    await _proofStep(() => _repo.approveProof(o.id), 'Delivery approved');
  }

  Future<void> _rejectProof(StoreOrder o) async {
    final note = await showTextSheet(context, title: 'Reject the proof', label: 'What should the rider do?', action: 'Reject proof');
    if (note == null) return;
    await _proofStep(() => _repo.rejectProof(o.id, note), 'Proof rejected. The rider has been told.');
  }

  Future<void> _verify(StoreOrder o) async {
    // The pharmacist (not the store account) signs: their name and
    // registration number, remembered on this device for the next one.
    final staff = ref.read(storeSessionProvider).staff;
    final r = await showVerifySheet(context, name: staff?.name ?? '', regNo: staff?.regNo ?? '');
    if (r == null) return;
    await ref.read(storeSessionProvider.notifier).setStaff(StaffMember(name: r.$1, regNo: r.$2));
    await _step(() => _repo.verify(o.id, name: r.$1, regNo: r.$2), done: 'Prescription verified');
  }

  Future<void> _reject(StoreOrder o) async {
    final r = await showRejectSheet(context);
    if (r == null) return;
    await _step(() => _repo.reject(o.id, code: r.$1, note: r.$2), done: 'Prescription rejected');
  }

  Future<void> _quote(StoreOrder o) async {
    final sent = await Navigator.of(context).push<bool>(CupertinoPageRoute(builder: (_) => QuoteEditor(order: o)));
    if (sent == true) {
      _reload();
      if (mounted) toast(context, tr('Prices sent to the customer'));
    }
  }

  Future<void> _pack(StoreOrder o) async {
    if (!await confirm(context, 'Pack this order?', 'Seal the bag and write the seal code on it.', ok: 'Packed')) return;
    var code = '';
    final ok = await _step(() async => code = await _repo.pack(o.id));
    if (ok && mounted && code.isNotEmpty) {
      await showAppSheet<void>(
        context,
        title: 'Seal code',
        subtitle: 'Write this on the sealed bag. The rider checks it at pickup.',
        builder: (c, sc) => SheetList(controller: sc, padding: sheetPad(c, top: 8), children: [
          Card2(
            color: kGreenTint,
            shadow: null,
            padding: const EdgeInsets.symmetric(vertical: 22),
            child: Center(child: SelectableText(code, style: ts(size: 34, w: 800, ls: 0.08, color: kGreen))),
          ),
          const SizedBox(height: 20),
          PrimaryButton('Done', onTap: () => Navigator.of(c).pop()),
        ]),
      );
    }
  }

  Future<void> _assign(StoreOrder o) async {
    final id = await showAppSheet<int>(
      context,
      title: 'Choose a rider',
      subtitle: 'The rider gets an offer and has to accept it. If they decline, you can choose another.',
      builder: (c, sc) => RiderPicker(controller: sc),
    );
    if (id == null) return;
    await _step(() => _repo.assignRider(o.id, id), done: 'Sent to the rider. Waiting for them to accept.');
  }

  Future<void> _uploadInvoice(StoreOrder o) async {
    if (kIsWeb) {
      // The counter PC: a photo or PDF from the computer's files.
      final file = await pickInvoiceFile();
      if (file == null) return;
      await _step(() async {
        final key = await uploadBytes(ref.read(partnerApiProvider), file, purpose: 'invoice');
        await _repo.attachInvoice(o.id, key);
      }, done: 'Invoice uploaded');
      return;
    }
    final source = await showAppSheet<PageSource>(
      context,
      title: 'Upload invoice',
      builder: (c, sc) => SheetList(controller: sc, padding: sheetPad(c, top: 4), children: [
        NGroup(inset: 16, [
          NRow(leading: const _Tile(Icons.photo_camera_outlined), title: 'Take a photo', onTap: () => Navigator.of(c).pop(PageSource.camera)),
          NRow(leading: const _Tile(Icons.photo_library_outlined), title: 'Choose a photo', onTap: () => Navigator.of(c).pop(PageSource.gallery)),
          NRow(leading: const _Tile(Icons.picture_as_pdf_outlined), title: 'Choose a PDF', onTap: () => Navigator.of(c).pop(PageSource.pdf)),
        ]),
      ]),
    );
    if (source == null) return;
    final pages = await pickPages(source, max: 1);
    if (pages.isEmpty) return;
    await _step(() async {
      final keys = await Uploader(ref.read(partnerApiProvider)).upload(pages, purpose: 'invoice');
      await _repo.attachInvoice(o.id, keys.first);
    }, done: 'Invoice uploaded');
  }

  Future<void> _openInvoice(StoreOrder o) async {
    try {
      final url = await _repo.invoiceLink(o.id);
      if (url.isNotEmpty && !url.startsWith('sample://')) await openUrl(url);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _cancel(StoreOrder o) async {
    final reason = await showTextSheet(context, title: 'Cancel order', label: 'Reason', action: 'Cancel order');
    if (reason == null) return;
    await _step(() => _repo.cancel(o.id, reason), done: 'Order cancelled');
  }
}

/// Where the order stands, as the customer order page's first card: an
/// icon in the status colour, the status, and how long a new one waited.
class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.order, required this.now});
  final StoreOrder order;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final (bg, fg) = statusColors(o.status);
    final late = o.isLate(now);
    final icon = switch (o.status) {
      'uploaded' || 'verified' => Icons.description_outlined,
      'quoted' || 'approved' => Icons.hourglass_top_rounded,
      'paid' => Icons.inventory_2_outlined,
      'packed' || 'out_for_delivery' => Icons.two_wheeler_rounded,
      'delivered' => Icons.check_circle_outline_rounded,
      'delivery_failed' => Icons.error_outline_rounded,
      _ => Icons.block_rounded,
    };
    final mins = o.waitMinutes(now);
    return Card2(
      padding: const EdgeInsets.all(18),
      color: late ? kRedTint : Colors.white,
      border: late ? Border.all(color: kRed, width: 1.5) : null,
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(color: late ? Colors.white : bg, borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, size: 22, color: late ? kRed : fg),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(statusLabel(o.status), size: 17, w: 800),
            if (o.tab == QueueTab.fresh)
              T(
                  mins < 1
                      ? tr('Came in just now')
                      : tr('Waiting {0} min').replaceAll('{0}', '$mins'),
                  size: 13,
                  w: late ? 800 : 400,
                  color: late ? kRed : kSub)
            else
              T(o.isCash ? 'Cash on delivery' : 'Paid online', size: 13, color: kSub),
          ]),
        ),
        if (late) const Pill('Late', bg: kRed, fg: Colors.white, size: 11, h: 22, padX: 8, w: 800),
      ]),
    );
  }
}

/// Who it is for and where it goes, as the customer page's "For" card.
class _Summary extends StatelessWidget {
  const _Summary({required this.order});
  final StoreOrder order;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final by = [o.customerName, o.customerMobile].where((x) => x.isNotEmpty).join(' · ');
    return Card2(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        HStack(gap: 12, [
          Initials(initialsOf(o.patientName), size: 40, fontSize: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(o.patientName.isEmpty ? tr('Patient') : o.patientName, size: 16, w: 800),
              if (by.isNotEmpty) T(tr('Ordered by {0}').replaceAll('{0}', by), size: 13, color: kSub),
            ]),
          ),
        ]),
        if (o.address.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: kLine))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.location_on_outlined, size: 18, color: kSapphire),
              const SizedBox(width: 10),
              Expanded(child: T(o.address, size: 14, color: kInk2, lh: 1.4)),
            ]),
          ),
        ],
        if (o.notes.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: kAmberSoft, borderRadius: BorderRadius.circular(12)),
            child: T(tr('Note: {0}').replaceAll('{0}', o.notes), size: 14, color: kInk2, lh: 1.4),
          ),
        ],
      ]),
    );
  }
}

/// The prescription: its pages (opening the viewer) and what was read
/// from it, as the customer page's "Read from your prescription" card.
class _Prescription extends StatelessWidget {
  const _Prescription({required this.order});
  final StoreOrder order;

  @override
  Widget build(BuildContext context) {
    final o = order;
    void open() => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => RxViewer(orderId: o.id)));
    return Card2(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const T('Prescription', size: 16, w: 800),
        if (o.readSummary.isNotEmpty) ...[
          const SizedBox(height: 2),
          T(o.readSummary, size: 13, color: kSub),
        ],
        if (o.fileCount > 0) ...[
          const SizedBox(height: 12),
          Tap(
            scale: 0.98,
            onTap: open,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                Container(
                  width: 44,
                  height: 54,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [sh(0, 2, 6, kInk10)],
                  ),
                  child: const Center(child: T('Rx', size: 16, w: 800, color: kSapphire)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T(o.fileCount == 1 ? tr('Prescription · 1 page') : tr('Prescription · {0} pages').replaceAll('{0}', '${o.fileCount}'),
                        size: 15, w: 700),
                    const T('Tap to read, zoom and turn', size: 13, color: kSub),
                  ]),
                ),
                const Sv('k619d45', size: 18, color: kSapphire),
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}

/// The medicines and the bill, as the customer page lists items.
class _Items extends StatelessWidget {
  const _Items({required this.order});
  final StoreOrder order;

  @override
  Widget build(BuildContext context) => Card2(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 10),
            child: T(order.items.length == 1 ? tr('1 medicine') : tr('{0} medicines').replaceAll('{0}', '${order.items.length}'), size: 16, w: 800),
          ),
          for (final it in order.items)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: kLine))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: it.available ? kBlueTint : kMist, borderRadius: BorderRadius.circular(12)),
                  child: Center(child: Sv('k10f0a7', size: 22, color: it.available ? kSapphire : kFaint)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(it.name, style: ts(size: 15, w: 700, color: it.available ? kInk : kMuted)),
                    if (it.replaces.isNotEmpty)
                      T(tr('Substitute for {0}').replaceAll('{0}', it.replaces), size: 13, color: kGreen)
                    else if (it.substituteFor != null && it.substituteFor! >= 0 && it.substituteFor! < order.items.length)
                      T(tr('Substitute for {0}').replaceAll('{0}', order.items[it.substituteFor!].name), size: 13, color: kGreen),
                    if (!it.available && it.unavailableReason.isNotEmpty)
                      T(unavailableReasonLabel(it.unavailableReason), size: 13, color: kRed),
                    if (!it.available && it.unavailableNote.isNotEmpty) T(it.unavailableNote, size: 13, color: kSub),
                    if (it.substituteName.isNotEmpty)
                      T(tr('Generic: {0} · ₹{1}').replaceAll('{0}', it.substituteName).replaceAll('{1}', it.substitutePrice), size: 13, color: kSub),
                  ]),
                ),
                const SizedBox(width: 8),
                T(it.available ? '${it.qty} × ₹${it.price}' : tr('Not available'), size: 14, w: 700, color: it.available ? kInk2 : kRed),
              ]),
            ),
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: kLine))),
            child: Column(children: [
              Row(children: [
                const Expanded(child: T('Delivery fee', size: 14, color: kInk2)),
                T('₹${order.deliveryFee}', size: 14, color: kInk2),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                const Expanded(child: T('Total', size: 16, w: 800)),
                T('₹${order.total}', size: 16, w: 800),
              ]),
            ]),
          ),
        ]),
      );
}

class _SealCode extends StatelessWidget {
  const _SealCode({required this.code});
  final String code;

  @override
  Widget build(BuildContext context) => Card2(
        color: kGreenTint,
        shadow: null,
        child: Row(children: [
          const Icon(Icons.lock_outline_rounded, size: 20, color: kGreen),
          const SizedBox(width: 10),
          const Expanded(child: T('Seal code', size: 14, w: 700, color: kGreen)),
          Tap(
            scale: 0.95,
            label: 'Copy seal code',
            onTap: () {
              Clipboard.setData(ClipboardData(text: code));
              toast(context, 'Copied');
            },
            child: Text(code, style: ts(size: 22, w: 800, color: kGreen, ls: 0.06)),
          ),
        ]),
      );
}

/// A row's icon in its tinted square, as the customer's sheets have them.
class _Tile extends StatelessWidget {
  const _Tile(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, size: 20, color: kSapphire),
      );
}

/// A form in a fitted sheet, as the customer's forms ([showFormSheet]),
/// with the action in [color] (red for reject and cancel).
Future<V?> _formSheet<V>(BuildContext context,
    {required String title,
    String? subtitle,
    required Widget Function(BuildContext, StateSetter) body,
    required String action,
    Color? color,
    required V? Function(StateSetter) onDone}) {
  return showAppSheet<V>(
    context,
    title: title,
    subtitle: subtitle,
    builder: (c, sc) => StatefulBuilder(
      builder: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: SheetList(controller: sc, padding: const EdgeInsets.fromLTRB(20, 4, 20, 20), children: [body(c, set)]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
              20, 8, 20, 16 + (MediaQuery.viewInsetsOf(c).bottom > 0 ? MediaQuery.viewInsetsOf(c).bottom : MediaQuery.paddingOf(c).bottom)),
          child: PrimaryButton(action, color: color, onTap: () {
            final r = onDone(set);
            if (r != null) {
              Navigator.of(c).pop(r);
            } else {
              HapticFeedback.heavyImpact();
            }
          }),
        ),
      ]),
    ),
  );
}

/// A masked call that didn't go through, in calm words.
String callErrorText(Object e) => switch (e is ApiException ? e.code : '') {
      'phone_missing' => tr('There’s no phone number to call on this order.'),
      'call_not_allowed' => tr('This call can’t be made now. Calls work while the order is open.'),
      'no_partner' => tr('No rider has this order yet.'),
      'call_failed' => tr('The call didn’t go through. Please try again in a minute.'),
      _ => friendlyError(e),
    };

/// Asks for the pharmacist's name and registration number (remembered on
/// this phone). Returns (name, regNo).
Future<(String, String)?> showVerifySheet(BuildContext context,
    {String name = '', String regNo = '', String title = 'Verify prescription', String action = 'Verify'}) {
  final n = TextEditingController(text: name);
  final r = TextEditingController(text: regNo);
  String? problem;
  return _formSheet<(String, String)>(
    context,
    title: title,
    subtitle: action == 'Verify'
        ? 'You confirm this is a valid prescription. Your name and registration number are saved with the order.'
        : 'Verifications on this device are signed with this name and registration number.',
    action: action,
    body: (c, set) => VStack(gap: 14, [
      NField(label: 'Pharmacist name', controller: n, autofill: const [AutofillHints.name]),
      NField(label: 'Registration number', controller: r),
      if (problem != null) T(problem!, size: 13, w: 600, color: kRed),
    ]),
    onDone: (set) {
      final name = n.text.trim(), reg = r.text.trim();
      if (name.isNotEmpty && reg.isNotEmpty) return (name, reg);
      set(() => problem = name.isEmpty ? 'Add the pharmacist’s name.' : 'Add the registration number.');
      return null;
    },
  );
}

/// Asks why a prescription is rejected: a ready note (prescription
/// expired, signature missing, not readable, not a prescription, medicine
/// not sold here) or the store's own words. Returns (reasonCode, note).
Future<(String, String)?> showRejectSheet(BuildContext context) {
  final note = TextEditingController();
  var picked = -1;
  String? problem;
  return _formSheet<(String, String)>(
    context,
    title: 'Reject prescription',
    subtitle: 'The customer sees the reason and can upload a new prescription.',
    action: 'Reject',
    color: kRed,
    body: (c, set) {
      final other = picked >= 0 && rejectPresets[picked].$1 == 'other';
      return VStack(gap: 16, [
        NGroup(inset: 16, [
          for (var i = 0; i < rejectPresets.length; i++)
            NRow(
              title: rejectPresets[i].$2,
              trailing: NRadio(value: picked == i),
              onTap: () => set(() {
                picked = i;
                problem = null;
              }),
            ),
        ]),
        NField(
          label: other ? 'Note for the customer (needed)' : 'Add a note (optional)',
          hint: other ? 'Say what is wrong' : null,
          controller: note,
          maxLines: 3,
        ),
        if (problem != null) T(problem!, size: 13, w: 600, color: kRed),
      ]);
    },
    onDone: (set) {
      if (picked < 0) {
        set(() => problem = 'Choose a reason.');
        return null;
      }
      final (code, label) = rejectPresets[picked];
      final extra = note.text.trim();
      if (code == 'other') {
        if (extra.isEmpty) {
          set(() => problem = 'Add a note for the customer.');
          return null;
        }
        return (code, extra);
      }
      // The ready note, in English as the server keeps it, and the store's words after it.
      return (code, extra.isEmpty ? label : '$label. $extra');
    },
  );
}

/// Asks for one line of text (a reason). Returns it, or null.
Future<String?> showTextSheet(BuildContext context, {required String title, required String label, required String action}) {
  final t = TextEditingController();
  String? problem;
  return _formSheet<String>(
    context,
    title: title,
    action: action,
    color: kRed,
    body: (c, set) => VStack(gap: 14, [
      NField(label: label, controller: t, autofocus: true, maxLines: 3),
      if (problem != null) T(problem!, size: 13, w: 600, color: kRed),
    ]),
    onDone: (set) {
      final v = t.text.trim();
      if (v.isNotEmpty) return v;
      set(() => problem = 'Add a reason.');
      return null;
    },
  );
}

/// Delivery partners to choose from, available ones first, as grouped rows
/// in a sheet. Pops the chosen id.
class RiderPicker extends ConsumerStatefulWidget {
  const RiderPicker({super.key, this.controller});

  /// The sheet's scroll controller ([showAppSheet]).
  final ScrollController? controller;

  @override
  ConsumerState<RiderPicker> createState() => _RiderPickerState();
}

class _RiderPickerState extends ConsumerState<RiderPicker> {
  late Future<List<Map<String, dynamic>>> _rows = ref.read(pharmacyRepoProvider).riders();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
        future: _rows,
        builder: (c, snap) {
          final Widget body;
          if (snap.hasError) {
            body = LoadError(snap.error, onRetry: () => setState(() => _rows = ref.read(pharmacyRepoProvider).riders()));
          } else if (snap.data == null) {
            body = const Padding(padding: EdgeInsets.all(32), child: Center(child: CupertinoActivityIndicator()));
          } else if (snap.data!.isEmpty) {
            body = const PartnerEmpty(
              icon: Icons.two_wheeler_rounded,
              title: 'No riders right now',
              body: 'Riders linked to your store show here. Ask SarvaMed to add one.',
            );
          } else {
            body = NGroup([
              for (final r in snap.data!)
                NRow(
                  leading: Initials(initialsOf('${r['name'] ?? ''}'), size: 40, fontSize: 13),
                  title: '${r['name'] ?? ''}',
                  sub: r['mobile'] == null ? null : '${r['mobile']}',
                  trailing: r['online'] == true
                      ? const Pill('Available', bg: kGreenTint, fg: kGreen)
                      : const Pill('Offline', bg: kMist, fg: kSub),
                  onTap: () => Navigator.of(c).pop(r['id'] is int ? r['id'] as int : int.tryParse('${r['id']}')),
                ),
            ]);
          }
          return SingleChildScrollView(
            controller: widget.controller,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: body,
          );
        },
      );
}

/// A coloured line across the top of the order.
class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.color, required this.bg, required this.text});
  final IconData icon;
  final Color color;
  final Color bg;
  final String text;

  @override
  Widget build(BuildContext context) => Card2(
        color: bg,
        shadow: null,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(child: T(text, size: 14, lh: 1.4, color: kInk2)),
        ]),
      );
}

/// The rider couldn't deliver: why, when, and what the store can do.
class _FailedBanner extends StatelessWidget {
  const _FailedBanner({required this.order});
  final StoreOrder order;

  @override
  Widget build(BuildContext context) {
    final f = order.deliveryFailure;
    final who = order.partnerName.isEmpty ? tr('The rider') : order.partnerName;
    final why = f == null || f.reason.isEmpty
        ? tr('{0} couldn’t deliver this order.').replaceAll('{0}', who)
        : tr('{0} couldn’t deliver: {1}').replaceAll('{0}', who).replaceAll('{1}', deliveryReasonLabel(f.reason));
    return Card2(
      color: kRedTint,
      shadow: null,
      padding: const EdgeInsets.all(16),
      border: Border.all(color: kRed, width: 1.5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.error_outline_rounded, color: kRed, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const T('Delivery failed', size: 15, w: 800, color: kRed),
            const SizedBox(height: 4),
            T(f?.at == null ? why : '$why · ${_StoreOrderScreenState._time(f!.at!)}', size: 14, lh: 1.4, color: kInk2),
            if (f != null && f.note.isNotEmpty) ...[
              const SizedBox(height: 4),
              T('“${f.note}”', size: 14, lh: 1.4, color: kInk2),
            ],
            const SizedBox(height: 6),
            const T('Try delivery again, or cancel the order.', size: 13, color: kSub),
          ]),
        ),
      ]),
    );
  }
}

/// The rider's proof of delivery (photos, why, a note) for the store to
/// approve or reject.
class _ProofCard extends StatelessWidget {
  const _ProofCard({required this.order});
  final StoreOrder order;

  @override
  Widget build(BuildContext context) {
    final p = order.proof;
    final who = order.partnerName.isEmpty ? tr('The rider') : order.partnerName;
    return Card2(
      color: kAmberSoft,
      shadow: null,
      padding: const EdgeInsets.all(16),
      border: Border.all(color: kAmberLine, width: 1.5),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.photo_camera_outlined, color: kAmber, size: 20),
          const SizedBox(width: 8),
          const Expanded(child: T('Check the delivery proof', size: 15, w: 800, color: kAmber)),
          if (p?.at != null) T(_StoreOrderScreenState._time(p!.at!), size: 13, color: kSub),
        ]),
        const SizedBox(height: 6),
        T(
            p == null || p.reason.isEmpty
                ? tr('{0} sent a proof of delivery.').replaceAll('{0}', who)
                : tr('{0} sent a proof: {1}').replaceAll('{0}', who).replaceAll('{1}', deliveryReasonLabel(p.reason)),
            size: 14,
            lh: 1.4,
            color: kInk2),
        if (p != null && p.note.isNotEmpty) ...[
          const SizedBox(height: 4),
          T('“${p.note}”', size: 14, lh: 1.4, color: kInk2),
        ],
        if (p != null && p.photos.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 96,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: p.photos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (c, i) => Tap(
                scale: 0.96,
                label: tr('Proof photo {0}').replaceAll('{0}', '${i + 1}'),
                onTap: () => Navigator.of(c).push(CupertinoPageRoute<void>(builder: (_) => _PhotoPage(url: p.photos[i]))),
                child: ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 96, height: 96, child: _ProofPhoto(url: p.photos[i]))),
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        const T('Approve to mark it delivered, or reject and tell the rider what to do.', size: 13, color: kSub, lh: 1.4),
      ]),
    );
  }
}

class _ProofPhoto extends StatelessWidget {
  const _ProofPhoto({required this.url, this.fit = BoxFit.cover});
  final String url;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    const placeholder = ColoredBox(color: kMist, child: Center(child: Icon(Icons.image_outlined, color: kFaint, size: 28)));
    if (!url.startsWith('http')) return placeholder;
    return Image.network(url, fit: fit, errorBuilder: (_, __, ___) => placeholder);
  }
}

class _PhotoPage extends StatelessWidget {
  const _PhotoPage({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) => NScreen(
        headerHeight: 60,
        header: const TopBar(title: 'Proof photo', titleSize: 19),
        slivers: [
          SliverFillRemaining(
            child: InteractiveViewer(maxScale: 5, child: Center(child: _ProofPhoto(url: url, fit: BoxFit.contain))),
          ),
        ],
      );
}

/// A rider declined the offer (or let it run out): who, why and when.
class _DeclineBanner extends StatelessWidget {
  const _DeclineBanner({required this.order});
  final StoreOrder order;

  @override
  Widget build(BuildContext context) {
    final d = order.lastDecline!;
    final who = d.partnerName.isEmpty ? tr('The rider') : d.partnerName;
    final line = d.expired
        ? tr('{0} did not answer in time.').replaceAll('{0}', who)
        : (d.reason.isEmpty
            ? tr('{0} declined.').replaceAll('{0}', who)
            : tr('{0} declined: {1}').replaceAll('{0}', who).replaceAll('{1}', declineReasonLabel(d.reason)));
    return Card2(
      color: kRedTint,
      shadow: null,
      padding: const EdgeInsets.all(16),
      border: Border.all(color: kRed, width: 1.5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.person_off_outlined, color: kRed, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const T('Rider declined — assign another', size: 15, w: 800, color: kRed),
            const SizedBox(height: 4),
            T(d.at == null ? line : '$line · ${_StoreOrderScreenState._time(d.at!)}', size: 14, lh: 1.4, color: kInk2),
          ]),
        ),
      ]),
    );
  }
}
