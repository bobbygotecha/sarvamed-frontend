import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/providers.dart';
import '../../native/kit/kit.dart';
import '../partner_layout.dart';
import '../pharmacy/pharmacy_data.dart' show declineReasonLabel, deliveryReasonLabel, statusLabel;
import 'admin_data.dart';
import 'admin_ui.dart';

/// One order as the SarvaMed team sees it: where it is stuck, the customer,
/// store, rider and payment, what the prescription said, the timeline (with
/// the team's own actions marked), and the actions: move it to another
/// store, assign a rider, change the status, cancel (with or without a
/// refund). Each action asks first.
class AdminOrderScreen extends ConsumerStatefulWidget {
  const AdminOrderScreen({super.key, required this.orderId, this.embedded = false, this.onClose});
  final String orderId;

  /// Beside the list (wide screens): a close button instead of back.
  final bool embedded;
  final VoidCallback? onClose;

  @override
  ConsumerState<AdminOrderScreen> createState() => _AdminOrderScreenState();
}

class _AdminOrderScreenState extends ConsumerState<AdminOrderScreen> {
  bool _busy = false;

  AdminRepo get _repo => ref.read(adminRepoProvider);

  Future<void> _run(Future<void> Function() fn, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await fn();
      if (mounted) toast(context, tr(done));
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      refreshAdmin(ref, orderId: widget.orderId);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reassign(AdminOrder o) async {
    final store = await showModalBottomSheet<AdminStore>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => _StorePicker(exceptId: o.storeId),
    );
    if (store == null || !mounted) return;
    final ok = await showAdminConfirm(
      context,
      title: 'Move to another store?',
      message: 'The order leaves its store and goes to the new one, which gets it as a new order. Any rider offer is withdrawn.',
      rows: [
        ('Order', '#${o.shortId}'),
        ('From', o.storeName.isEmpty ? '—' : o.storeName),
        ('To', store.name),
      ],
      action: 'Move order',
    );
    if (!ok) return;
    await _run(() => _repo.reassignStore(o.id, store.id), 'Order moved to the new store');
  }

  Future<void> _assign(AdminOrder o) async {
    final rider = await showModalBottomSheet<AdminRider>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => const _RiderPicker(),
    );
    if (rider == null || !mounted) return;
    final ok = await showAdminConfirm(
      context,
      title: 'Assign this rider?',
      message: 'The rider gets an offer and has to accept it. The store sees who is coming.',
      rows: [
        ('Order', '#${o.shortId}'),
        ('Rider', rider.name),
        ('Now', riderStateLabel(rider)),
        if (o.partnerName.isNotEmpty) ('Replaces', o.partnerName),
      ],
      action: 'Assign rider',
    );
    if (!ok) return;
    await _run(() => _repo.assignPartner(o.id, rider.id), 'Sent to the rider. Waiting for them to accept.');
  }

  Future<void> _cancel(AdminOrder o) async {
    final r = await showModalBottomSheet<(String, bool)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => _CancelSheet(order: o),
    );
    if (r == null || !mounted) return;
    final ok = await showAdminConfirm(
      context,
      title: 'Cancel this order?',
      message: 'The customer, the store and any rider are told. This cannot be undone.',
      rows: [
        ('Order', '#${o.shortId}'),
        ('Reason', r.$1),
        if (o.refundable) ('Refund', r.$2 ? tr('Yes, refund {0}').replaceAll('{0}', inr(o.paidPaise ?? o.totalPaise)) : tr('No')),
      ],
      action: 'Cancel order',
      destructive: true,
    );
    if (!ok) return;
    await _run(() => _repo.cancel(o.id, reason: r.$1, refund: r.$2), 'Order cancelled');
  }

  Future<void> _reattempt(AdminOrder o) async {
    if (!await confirm(context, 'Try delivery again?', 'The rider takes the order out again. Call the customer first if you can.', ok: 'Try again')) {
      return;
    }
    await _run(() => _repo.reattempt(o.id), 'Sent out again');
  }

  Future<void> _approveProof(AdminOrder o) async {
    if (!await confirm(context, 'Approve this delivery?', 'The order is marked delivered.', ok: 'Approve')) return;
    await _run(() => _repo.approveProof(o.id), 'Delivery approved');
  }

  Future<void> _rejectProof(AdminOrder o) async {
    final note = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _NoteSheet(title: 'Reject the proof', label: 'What should the rider do?', action: 'Reject proof'),
    );
    if (note == null) return;
    await _run(() => _repo.rejectProof(o.id, note), 'Proof rejected');
  }

  Future<void> _status(AdminOrder o) async {
    final next = o.nextManualStatus;
    if (next == null) return;
    final r = await showModalBottomSheet<(String, String)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => _StatusSheet(current: o.status, next: next),
    );
    if (r == null || !mounted) return;
    final ok = await showAdminConfirm(
      context,
      title: 'Change the status?',
      message: 'Only for fixing a delivery that is stuck. The customer and the store see the new status; your note is kept on the timeline.',
      rows: [
        ('Order', '#${o.shortId}'),
        ('From', tr(statusLabel(o.status))),
        ('To', tr(statusLabel(r.$1))),
        ('Note', r.$2),
      ],
      action: 'Change status',
      destructive: true,
    );
    if (!ok) return;
    await _run(() => _repo.setStatus(o.id, status: r.$1, note: r.$2), 'Status changed');
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(adminOrderProvider(widget.orderId));
    final now = ref.watch(clockProvider)();
    final o = value.valueOrNull;
    final title = T(o == null ? tr('Order') : '#${o.shortId}', size: 18, w: 800);
    Widget body;
    if (o == null) {
      body = value.hasError
          ? ListView(padding: const EdgeInsets.all(20), children: [
              LoadError(value.error, onRetry: () => ref.invalidate(adminOrderProvider(widget.orderId))),
            ])
          : const Center(child: CupertinoActivityIndicator());
    } else {
      body = RefreshIndicator(
        onRefresh: () => ref.refresh(adminOrderProvider(widget.orderId).future),
        child: PartnerWidth(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            _Summary(order: o, now: now),
            const SizedBox(height: 12),
            _Actions(
              order: o,
              busy: _busy,
              onReassign: () => _reassign(o),
              onAssign: () => _assign(o),
              onStatus: () => _status(o),
              onCancel: () => _cancel(o),
              onApproveProof: () => _approveProof(o),
              onReattempt: () => _reattempt(o),
              onRejectProof: () => _rejectProof(o),
            ),
            if (o.deliveryFailed || o.proofPending) ...[
              const SizedBox(height: 12),
              _DeliveryIssue(order: o, now: now),
            ],
            if (o.lastDecline != null) ...[
              const SizedBox(height: 12),
              _Decline(order: o, now: now),
            ],
            const SizedBox(height: 12),
            AdminSection(
              title: 'People',
              child: Column(children: [
                KV('Patient', o.patientName),
                KV('Customer', [o.customerName, o.customerMobile].where((s) => s.isNotEmpty).join(' · ')),
                KV('Address', o.address),
                KV('Store', [o.storeName, o.storeMobile].where((s) => s.isNotEmpty).join(' · ')),
                KV(
                  'Rider',
                  o.partnerName.isEmpty
                      ? tr('Not assigned')
                      : [o.partnerName, o.partnerMobile, if (o.assignmentStatus.isNotEmpty) tr(assignmentLabel(o.assignmentStatus))]
                          .where((s) => s.isNotEmpty)
                          .join(' · '),
                ),
                if (o.pharmacistName.isNotEmpty) KV('Verified by', '${o.pharmacistName} (${o.pharmacistRegNo})'),
              ]),
            ),
            const SizedBox(height: 12),
            AdminSection(
              title: 'Payment',
              child: Column(children: [
                KV('Method', tr(payMethodLabel(o.payMethod))),
                KV('Status', tr(payStatusLabel(o.payStatus)), color: o.payStatus == 'paid' ? kGreen : kInk),
                KV('Total', o.totalPaise > 0 ? inr(o.totalPaise) : ''),
                if (o.paidPaise != null) KV('Paid', inr(o.paidPaise!)),
                if (o.payProvider.isNotEmpty) KV('Provider', o.payProvider),
                if (o.payReference.isNotEmpty) KV('Reference', o.payReference),
                if (o.refundStatus.isNotEmpty) KV('Refund', tr(refundLabel(o.refundStatus))),
              ]),
            ),
            if (o.items.isNotEmpty) ...[
              const SizedBox(height: 12),
              AdminSection(
                title: 'Medicines',
                child: Column(children: [
                  for (final i in o.items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(children: [
                        Expanded(child: T('${i.name} × ${i.qty}', size: 14, w: 600, color: i.available ? kInk : kMuted)),
                        T(i.available ? '₹${i.price}' : tr('Not available'), size: 14, color: kSub),
                      ]),
                    ),
                ]),
              ),
            ],
            if (o.read.isNotEmpty) ...[
              const SizedBox(height: 12),
              AdminSection(
                title: 'Read from the prescription',
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (o.readSummary.isNotEmpty) T(o.readSummary, size: 14, w: 700),
                  for (final m in o.readMedicines) T('• $m', size: 14, color: kBody, lh: 1.5),
                  if (o.readSummary.isEmpty && o.readMedicines.isEmpty) const T('Nothing could be read.', size: 14, color: kSub),
                ]),
              ),
            ],
            const SizedBox(height: 12),
            AdminSection(title: 'Timeline', child: _Timeline(entries: o.timeline, now: now)),
          ]),
        ),
      );
    }
    if (widget.embedded) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
          child: Row(children: [
            Expanded(child: title),
            if (_busy) const CupertinoActivityIndicator(),
            IconButton(tooltip: tr('Close'), icon: const Icon(Icons.close_rounded, color: kInk), onPressed: widget.onClose),
          ]),
        ),
        Expanded(child: body),
      ]);
    }
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: kInk,
        title: title,
        actions: [if (_busy) const Padding(padding: EdgeInsets.only(right: 16), child: CupertinoActivityIndicator())],
      ),
      body: body,
    );
  }
}

/// Where the rider offer stands, in words.
String assignmentLabel(String s) => switch (s) {
      'offered' => 'Waiting to accept',
      'accepted' => 'Accepted',
      'declined' => 'Declined',
      'expired' => 'Did not answer in time',
      _ => s.replaceAll('_', ' '),
    };

String payMethodLabel(String m) => switch (m) {
      'cash' => 'Cash on delivery',
      'online' || 'upi' || 'card' => 'Paid online',
      '' => '—',
      _ => m,
    };

String payStatusLabel(String s) => switch (s) {
      'paid' || 'captured' => 'Paid',
      'unpaid' || 'pending' || 'created' => 'Not paid yet',
      'failed' => 'Failed',
      'refunded' => 'Refunded',
      'refund_pending' => 'Refund on its way',
      '' => '—',
      _ => s.replaceAll('_', ' '),
    };

/// Why an order is stuck, in words (codes from the server, or its words).
String stuckReasonLabel(String r) => switch (r) {
      'unverified' => 'The store has not verified the prescription in time',
      'no_rider' => 'No rider has accepted it',
      'late_delivery' => 'The delivery is running late',
      'proof_pending' => 'The rider’s proof of delivery is waiting to be checked',
      'delivery_failed' => 'The delivery failed and nobody has sent it again',
      '' => 'This order has waited too long at this step.',
      _ => r,
    };

String refundLabel(String s) => switch (s) {
      'pending' || 'refund_pending' || 'processing' => 'Refund on its way',
      'refunded' || 'processed' => 'Refunded',
      'failed' => 'Failed',
      _ => s.replaceAll('_', ' '),
    };

/// A rider's state now: "Online · 1 delivery", "Offline".
String riderStateLabel(AdminRider r) {
  final parts = <String>[
    tr(r.online ? 'Online' : 'Offline'),
    if (r.activeDeliveries > 0) tr('{0} active deliveries').replaceAll('{0}', '${r.activeDeliveries}'),
    if (!r.active) tr('Switched off'),
  ];
  return parts.join(' · ');
}

/// A timeline entry's words.
String timelineLabel(String what) {
  if (adminOrderStatuses.contains(what) || what == 'declined') return statusLabel(what);
  return switch (what) {
    'reassign_store' || 'store_reassigned' => 'Moved to another store',
    'assign_partner' || 'partner_assigned' => 'Rider assigned',
    'partner_accepted' => 'Rider accepted',
    'partner_declined' => 'Rider declined',
    'delivery_failed' => 'Delivery failed',
    'proof_submitted' => 'Rider sent a proof of delivery',
    'proof_approved' => 'Proof approved',
    'proof_rejected' => 'Proof rejected',
    'cancel' || 'cancelled_by_admin' => 'Cancelled by the SarvaMed team',
    'status' || 'status_changed' => 'Status changed by the SarvaMed team',
    'refund' || 'refund_started' => 'Refund started',
    'payment' || 'payment_captured' => 'Payment received',
    'viewed' || 'view' => 'Opened by the SarvaMed team',
    '' => 'Update',
    _ => what.replaceAll('_', ' '),
  };
}

class _Summary extends StatelessWidget {
  const _Summary({required this.order, required this.now});
  final AdminOrder order;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final o = order;
    return Card2(
      border: o.stuck ? Border.all(color: kRed, width: 1.5) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          AdminStatusPill(statusLabel(o.status), tone: statusTone(o.status)),
          if (o.stuck) const AdminStatusPill('Stuck', tone: Tone.red),
          if (o.riderDeclined) const AdminStatusPill('Rider declined — assign another', tone: Tone.red),
          if (o.waitingForRider) const AdminStatusPill('Waiting for rider to accept', tone: Tone.amber),
        ]),
        const SizedBox(height: 8),
        T(tr('Placed {0} · {1} ago').replaceAll('{0}', adminTime(o.createdAt, now)).replaceAll('{1}', adminAgo(o.createdAt, now)),
            size: 13, color: kSub),
        if (o.stuck) ...[
          const SizedBox(height: 8),
          T(stuckReasonLabel(o.stuckReason), size: 14, w: 700, color: kRed, lh: 1.4),
          if (o.stuckSince != null) T(tr('Stuck for {0}').replaceAll('{0}', adminAgo(o.stuckSince, now)), size: 13, color: kRed),
        ],
        if (o.cancelledReason.isNotEmpty) ...[
          const SizedBox(height: 8),
          T(tr('Cancelled: {0}').replaceAll('{0}', o.cancelledReason), size: 14, color: kRed, lh: 1.4),
        ],
        const SizedBox(height: 4),
        SelectableText(o.id, style: ts(size: 12, color: kMuted)),
      ]),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.order,
    required this.busy,
    required this.onReassign,
    required this.onAssign,
    required this.onStatus,
    required this.onCancel,
    required this.onApproveProof,
    required this.onRejectProof,
    required this.onReattempt,
  });
  final AdminOrder order;
  final bool busy;
  final VoidCallback onReassign;
  final VoidCallback onAssign;
  final VoidCallback onStatus;
  final VoidCallback onCancel;
  final VoidCallback onApproveProof;
  final VoidCallback onRejectProof;
  final VoidCallback onReattempt;

  @override
  Widget build(BuildContext context) {
    final o = order;
    if (o.finished) {
      return const Card2(child: T('This order is finished. Nothing more can be done to it here.', size: 14, color: kSub, lh: 1.4));
    }
    final canAssign = const {'approved', 'paid', 'packed'}.contains(o.status);
    final next = o.nextManualStatus;
    Widget button(String label, IconData icon, VoidCallback? onTap, {Color color = kSapphire}) => OutlinedButton.icon(
          onPressed: busy ? null : onTap,
          icon: Icon(icon, size: 18, color: color),
          label: Text(tr(label), style: ts(size: 14, w: 700, color: color)),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: color == kRed ? kRed : kBorderStrong),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        );
    return AdminSection(
      title: 'Actions',
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        // The server allows these only at the right step.
        if (o.proofPending) ...[
          button('Approve delivery', Icons.verified_outlined, onApproveProof, color: kGreen),
          button('Reject proof', Icons.block_rounded, onRejectProof, color: kRed),
        ],
        if (o.deliveryFailed) button('Try delivery again', Icons.replay_rounded, onReattempt),
        if (o.canReassignStore) button('Move to another store', Icons.storefront_outlined, onReassign),
        if (canAssign)
          button(o.riderDeclined || o.hasPartner ? 'Assign another rider' : 'Assign rider', Icons.two_wheeler_rounded, onAssign),
        if (next != null) button(next == 'delivered' ? 'Mark delivered' : 'Mark out for delivery', Icons.edit_note_rounded, onStatus),
        button('Cancel order', Icons.cancel_outlined, onCancel, color: kRed),
      ]),
    );
  }
}

/// A failed delivery (why) or the rider's proof (photos, why, note).
class _DeliveryIssue extends StatelessWidget {
  const _DeliveryIssue({required this.order, required this.now});
  final AdminOrder order;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final f = o.deliveryFailure;
    final p = o.proof;
    final failed = o.deliveryFailed && !o.proofPending;
    final reason = failed ? (f?.reason ?? '') : (p?.reason ?? '');
    final note = failed ? (f?.note ?? '') : (p?.note ?? '');
    final at = failed ? f?.at : p?.at;
    return Card2(
      color: failed ? kRedTint : kAmberSoft,
      shadow: null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(failed ? Icons.error_outline_rounded : Icons.photo_camera_outlined, color: failed ? kRed : kAmber),
          const SizedBox(width: 10),
          Expanded(child: T(failed ? 'Delivery failed' : 'The rider sent a proof of delivery', size: 15, w: 800, color: failed ? kRed : kAmber)),
          if (at != null) T(adminTime(at, now), size: 12, color: kSub),
        ]),
        if (reason.isNotEmpty) ...[const SizedBox(height: 6), T(deliveryReasonLabel(reason), size: 14, w: 700, color: kInk2)],
        if (note.isNotEmpty) ...[const SizedBox(height: 2), T('“$note”', size: 14, color: kInk2, lh: 1.4)],
        if (!failed && p != null && p.photos.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final url in p.photos)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 96,
                  height: 96,
                  child: url.startsWith('http')
                      ? Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: kMist))
                      : const ColoredBox(color: kMist, child: Center(child: Icon(Icons.image_outlined, color: kFaint))),
                ),
              ),
          ]),
        ],
        if (failed) ...[
          const SizedBox(height: 6),
          const T('The store can send it again or cancel it.', size: 13, color: kSub),
        ],
      ]),
    );
  }
}

/// Asks for a note (required). Pops it.
class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.title, required this.label, required this.action});
  final String title;
  final String label;
  final String action;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          T(widget.title, size: 20, w: 800),
          const SizedBox(height: 12),
          _AdminField(controller: _note, label: widget.label, onChanged: () => setState(() {})),
          const SizedBox(height: 16),
          PrimaryButton(widget.action, color: kRed, enabled: _note.text.trim().isNotEmpty, onTap: () {
            if (_note.text.trim().isEmpty) return;
            Navigator.of(context).pop(_note.text.trim());
          }),
        ]),
      );
}

class _Decline extends StatelessWidget {
  const _Decline({required this.order, required this.now});
  final AdminOrder order;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final d = order.lastDecline!;
    final who = d.partnerName.isEmpty ? tr('The rider') : d.partnerName;
    final text = d.expired
        ? tr('{0} did not answer in time.').replaceAll('{0}', who)
        : (d.reason.isEmpty ? tr('{0} declined.').replaceAll('{0}', who) : tr('{0} declined: {1}').replaceAll('{0}', who).replaceAll('{1}', declineReasonLabel(d.reason)));
    return Card2(
      color: kRedTint,
      shadow: null,
      child: Row(children: [
        const Icon(Icons.do_not_disturb_on_outlined, color: kRed),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(text, size: 14, w: 700, color: kRed, lh: 1.35),
            if (d.at != null) T(adminTime(d.at, now), size: 12, color: kRed),
          ]),
        ),
      ]),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.entries, required this.now});
  final List<TimelineEntry> entries;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const T('No timeline yet.', size: 14, color: kSub);
    return Column(children: [
      for (final e in entries.reversed)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 92, child: T(adminTime(e.at, now), size: 13, w: 700, color: kSub)),
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(top: 4, right: 10),
              decoration: BoxDecoration(color: e.byAdmin ? kAmber : kSapphire, shape: BoxShape.circle),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  T(timelineLabel(e.what), size: 14, w: 700),
                  if (e.byAdmin) const AdminStatusPill('SarvaMed team', tone: Tone.amber),
                ]),
                if (e.note.isNotEmpty) T(e.note, size: 13, color: kBody, lh: 1.35),
                if (e.actor.isNotEmpty && !e.byAdmin) T(e.actor, size: 12, color: kMuted),
                if (e.actor.isNotEmpty && e.byAdmin && e.actor != 'SarvaMed team') T(e.actor, size: 12, color: kMuted),
              ]),
            ),
          ]),
        ),
    ]);
  }
}

/// Asks why the order is cancelled and whether to refund. Pops (reason, refund).
class _CancelSheet extends StatefulWidget {
  const _CancelSheet({required this.order});
  final AdminOrder order;

  @override
  State<_CancelSheet> createState() => _CancelSheetState();
}

class _CancelSheetState extends State<_CancelSheet> {
  final _reason = TextEditingController();
  late bool _refund = widget.order.refundable;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const T('Cancel order', size: 20, w: 800),
        const SizedBox(height: 6),
        const T('Say why. The customer and the store see the reason.', size: 14, lh: 1.4, color: kSub),
        const SizedBox(height: 16),
        _AdminField(label: 'Reason', controller: _reason, onChanged: () => setState(() {})),
        if (o.refundable)
          AdminSwitchRow(
            label: 'Refund the customer',
            note: tr('{0} paid online goes back to the customer.').replaceAll('{0}', inr(o.paidPaise ?? o.totalPaise)),
            value: _refund,
            onChanged: (v) => setState(() => _refund = v),
          )
        else
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: T('Nothing was paid online, so there is nothing to refund.', size: 13, color: kSub),
          ),
        const SizedBox(height: 16),
        PrimaryButton('Next',
            enabled: _reason.text.trim().isNotEmpty, onTap: () => Navigator.of(context).pop((_reason.text.trim(), o.refundable && _refund))),
      ]),
    );
  }
}

/// Asks for the note (required) before moving the order one step on. Pops (status, note).
class _StatusSheet extends StatefulWidget {
  const _StatusSheet({required this.current, required this.next});
  final String current;
  final String next;

  @override
  State<_StatusSheet> createState() => _StatusSheetState();
}

class _StatusSheetState extends State<_StatusSheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const T('Change status', size: 20, w: 800),
          const SizedBox(height: 6),
          T(tr('{0} → {1}').replaceAll('{0}', tr(statusLabel(widget.current))).replaceAll('{1}', tr(statusLabel(widget.next))),
              size: 15, w: 700, color: kInk2),
          const SizedBox(height: 16),
          _AdminField(label: 'Note (why)', controller: _note, onChanged: () => setState(() {})),
          const SizedBox(height: 16),
          PrimaryButton('Next',
              enabled: _note.text.trim().isNotEmpty, onTap: () => Navigator.of(context).pop((widget.next, _note.text.trim()))),
        ]),
      );
}

class _AdminField extends StatelessWidget {
  const _AdminField({required this.label, required this.controller, required this.onChanged});
  final String label;
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        onChanged: (_) => onChanged(),
        maxLength: 300,
        style: ts(size: 15, w: 600),
        decoration: InputDecoration(
          labelText: tr(label),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      );
}

/// Active stores to move an order to, with search. Pops the store.
class _StorePicker extends ConsumerStatefulWidget {
  const _StorePicker({this.exceptId});
  final int? exceptId;

  @override
  ConsumerState<_StorePicker> createState() => _StorePickerState();
}

class _StorePickerState extends ConsumerState<_StorePicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(adminStoresProvider((_q, 1)));
    final rows = [
      for (final s in value.valueOrNull?.items ?? const <AdminStore>[])
        if (s.active && s.id != widget.exceptId) s,
    ];
    return _PickerFrame(
      title: 'Move to which store?',
      hint: 'Store name or mobile',
      onSearch: (q) => setState(() => _q = q),
      value: value,
      onRetry: () => ref.invalidate(adminStoresProvider((_q, 1))),
      empty: 'No other active store found.',
      children: [
        for (final s in rows)
          ListTile(
            leading: Icon(Icons.storefront_outlined, color: s.isOpen ? kSapphire : kMuted),
            title: T(s.name, size: 15, w: 700),
            subtitle: T(
                [tr(s.isOpen ? 'Open' : 'Closed'), if (s.pincodes.isNotEmpty) s.pincodes.join(', ')].join(' · '),
                size: 13,
                color: kSub),
            onTap: () => Navigator.of(context).pop(s),
          ),
      ],
    );
  }
}

/// Active riders, online first. Pops the rider.
class _RiderPicker extends ConsumerStatefulWidget {
  const _RiderPicker();

  @override
  ConsumerState<_RiderPicker> createState() => _RiderPickerState();
}

class _RiderPickerState extends ConsumerState<_RiderPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(adminRidersProvider((_q, 1)));
    final rows = [
      for (final r in value.valueOrNull?.items ?? const <AdminRider>[])
        if (r.active) r,
    ]..sort((a, b) => (a.online == b.online ? 0 : (a.online ? -1 : 1)) * 2 + (a.busy == b.busy ? 0 : (a.busy ? 1 : -1)));
    return _PickerFrame(
      title: 'Assign which rider?',
      hint: 'Rider name or mobile',
      onSearch: (q) => setState(() => _q = q),
      value: value,
      onRetry: () => ref.invalidate(adminRidersProvider((_q, 1))),
      empty: 'No active rider found.',
      children: [
        for (final r in rows)
          ListTile(
            leading: Icon(Icons.two_wheeler_rounded, color: r.online ? kGreen : kMuted),
            title: T(r.name, size: 15, w: 700),
            subtitle: T(riderStateLabel(r), size: 13, color: kSub),
            onTap: () => Navigator.of(context).pop(r),
          ),
      ],
    );
  }
}

class _PickerFrame extends StatelessWidget {
  const _PickerFrame({
    required this.title,
    required this.hint,
    required this.onSearch,
    required this.value,
    required this.onRetry,
    required this.empty,
    required this.children,
  });
  final String title;
  final String hint;
  final ValueChanged<String> onSearch;
  final AsyncValue<Object?> value;
  final VoidCallback onRetry;
  final String empty;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 10), child: T(title, size: 20, w: 800)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: AdminSearchField(hint: hint, onSearch: onSearch)),
            const SizedBox(height: 8),
            Flexible(
              child: value.hasError && !value.hasValue
                  ? Padding(padding: const EdgeInsets.all(20), child: LoadError(value.error, onRetry: onRetry))
                  : !value.hasValue
                      ? const Padding(padding: EdgeInsets.all(24), child: Center(child: CupertinoActivityIndicator()))
                      : children.isEmpty
                          ? Padding(padding: const EdgeInsets.all(24), child: T(empty, size: 14, color: kSub, align: TextAlign.center))
                          : ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 16), children: children),
            ),
          ]),
        ),
      );
}
