import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/device/media.dart';
import '../../core/device/upload.dart';
import '../../native/kit/actions.dart';
import '../../native/kit/kit.dart';
import '../partner_providers.dart';
import 'pharmacy_data.dart';
import 'quote_editor.dart';
import 'rx_viewer.dart';

/// One order, with the next step the store can take.
class StoreOrderScreen extends ConsumerStatefulWidget {
  const StoreOrderScreen({super.key, required this.orderId});
  final String orderId;

  @override
  ConsumerState<StoreOrderScreen> createState() => _StoreOrderScreenState();
}

class _StoreOrderScreenState extends ConsumerState<StoreOrderScreen> {
  bool _busy = false;

  PharmacyRepo get _repo => ref.read(pharmacyRepoProvider);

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
      if (next.valueOrNull?.orderId == widget.orderId) _reload();
    });
    final value = ref.watch(storeOrderProvider(widget.orderId));
    final o = value.valueOrNull;
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: kInk,
        title: T(o == null ? 'Order' : '#${o.shortId}', size: 18, w: 800),
      ),
      body: o == null
          ? (value.hasError
              ? ListView(padding: const EdgeInsets.all(20), children: [LoadError(value.error, onRetry: _reload)])
              : const Center(child: CupertinoActivityIndicator()))
          : RefreshIndicator(
              onRefresh: () => ref.refresh(storeOrderProvider(widget.orderId).future),
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
                _Summary(order: o),
                const SizedBox(height: 12),
                if (o.fileCount > 0) ...[
                  _PagesButton(order: o),
                  const SizedBox(height: 12),
                ],
                if (o.items.isNotEmpty) ...[
                  _Items(order: o),
                  const SizedBox(height: 12),
                ],
                if (o.sealCode.isNotEmpty && (o.status == 'packed' || o.status == 'out_for_delivery')) ...[
                  _SealCode(code: o.sealCode),
                  const SizedBox(height: 12),
                ],
                ..._actions(o),
              ]),
            ),
    );
  }

  List<Widget> _actions(StoreOrder o) {
    final out = <Widget>[];
    void add(Widget w) => out
      ..add(w)
      ..add(const SizedBox(height: 10));
    void note(String text) => add(Card2(color: kBlueTint, shadow: null, child: T(text, size: 14, lh: 1.45, color: kInk2)));

    switch (o.status) {
      case 'uploaded':
        add(PrimaryButton('Verify prescription', loading: _busy, onTap: () => _verify(o)));
        add(SecondaryButton('Reject', color: kRed, onTap: () => _reject(o)));
      case 'verified':
        if (o.pharmacistName.isNotEmpty) note(tr('Verified by {0} ({1})').replaceAll('{0}', o.pharmacistName).replaceAll('{1}', o.pharmacistRegNo));
        add(PrimaryButton('Send prices', loading: _busy, onTap: () => _quote(o)));
      case 'quoted':
        note(o.quoteExpiresAt == null
            ? 'Waiting for the customer to approve the prices.'
            : tr('Waiting for the customer to approve the prices. The quote closes at {0}.').replaceAll('{0}', _time(o.quoteExpiresAt!)));
        add(SecondaryButton('Change prices', onTap: () => _quote(o)));
      case 'approved' when !o.isCash:
        note('The customer approved. Waiting for the online payment.');
      case 'approved' || 'paid':
        note(o.isCash ? 'Cash on delivery: the rider collects the money.' : 'Paid online.');
        add(PrimaryButton('Pack order', loading: _busy, onTap: () => _pack(o)));
        add(SecondaryButton(o.hasPartner ? 'Change rider' : 'Assign rider', onTap: () => _assign(o)));
      case 'packed':
        if (o.hasPartner) {
          note(tr('{0} will pick this up. Check the seal code with the rider.').replaceAll('{0}', o.partnerName));
        }
        add(o.hasPartner
            ? SecondaryButton('Change rider', onTap: () => _assign(o))
            : PrimaryButton('Assign rider', loading: _busy, onTap: () => _assign(o)));
      case 'out_for_delivery':
        note(tr('{0} is delivering this order.').replaceAll('{0}', o.partnerName.isEmpty ? tr('The rider') : o.partnerName));
      case 'rejected':
        note(tr('Rejected: {0}').replaceAll('{0}', tr(rejectReasons.firstWhere((r) => r.$1 == o.rejectCode, orElse: () => ('', 'Other reason')).$2)));
      case 'cancelled' || 'declined':
        if (o.cancelledReason.isNotEmpty) note(o.cancelledReason);
    }

    const invoiceStatuses = {'approved', 'paid', 'packed', 'out_for_delivery', 'delivered'};
    if (invoiceStatuses.contains(o.status)) {
      add(o.hasInvoice
          ? SecondaryButton('Open invoice', onTap: () => _openInvoice(o))
          : SecondaryButton('Upload invoice', onTap: () => _uploadInvoice(o)));
    }
    const cancellable = {'uploaded', 'verified', 'quoted', 'approved', 'paid', 'packed', 'out_for_delivery'};
    if (cancellable.contains(o.status)) {
      out.add(Center(child: LinkButton('Cancel order', color: kRed, onTap: () => _cancel(o))));
    }
    return out;
  }

  static String _time(DateTime t) {
    final l = t.toLocal();
    return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _verify(StoreOrder o) async {
    final memory = ref.read(pharmacistMemoryProvider);
    final r = await showVerifySheet(context, name: memory.name, regNo: memory.regNo);
    if (r == null) return;
    await memory.save(r.$1, r.$2);
    await _step(() => _repo.verify(o.id, name: r.$1, regNo: r.$2), done: 'Prescription verified');
  }

  Future<void> _reject(StoreOrder o) async {
    final r = await showRejectSheet(context);
    if (r == null) return;
    await _step(() => _repo.reject(o.id, code: r.$1, note: r.$2), done: 'Prescription rejected');
  }

  Future<void> _quote(StoreOrder o) async {
    final sent = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => QuoteEditor(order: o)));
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
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(tr('Seal code')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            T(tr('Write this on the sealed bag. The rider checks it at pickup.'), size: 14, lh: 1.4, color: kSub),
            const SizedBox(height: 16),
            SelectableText(code, style: ts(size: 32, w: 800, ls: 0.08)),
          ]),
          actions: [TextButton(onPressed: () => Navigator.of(c).pop(), child: Text(tr('Done')))],
        ),
      );
    }
  }

  Future<void> _assign(StoreOrder o) async {
    final id = await showModalBottomSheet<int>(context: context, showDragHandle: true, builder: (_) => const RiderPicker());
    if (id == null) return;
    await _step(() => _repo.assignRider(o.id, id), done: 'Rider assigned');
  }

  Future<void> _uploadInvoice(StoreOrder o) async {
    final source = await showModalBottomSheet<PageSource>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(tr('Take a photo')),
              onTap: () => Navigator.of(c).pop(PageSource.camera)),
          ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(tr('Choose a photo')),
              onTap: () => Navigator.of(c).pop(PageSource.gallery)),
          ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined), title: Text(tr('Choose a PDF')), onTap: () => Navigator.of(c).pop(PageSource.pdf)),
        ]),
      ),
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

class _Summary extends StatelessWidget {
  const _Summary({required this.order});
  final StoreOrder order;

  @override
  Widget build(BuildContext context) {
    final o = order;
    return Card2(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: T(o.patientName.isEmpty ? tr('Patient') : o.patientName, size: 18, w: 800)),
          Pill(statusLabel(o.status)),
        ]),
        if (o.customerName.isNotEmpty || o.customerMobile.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: T(tr('Ordered by {0}').replaceAll('{0}', [o.customerName, o.customerMobile].where((x) => x.isNotEmpty).join(' · ')),
                  size: 14, color: kBody),
            ),
            if (o.customerMobile.isNotEmpty)
              IconButton(
                tooltip: tr('Call'),
                icon: const Icon(Icons.call_outlined, color: kSapphire, size: 20),
                onPressed: () => call(o.customerMobile),
              ),
          ]),
        ],
        if (o.address.isNotEmpty) ...[
          const SizedBox(height: 4),
          T(o.address, size: 14, color: kSub, lh: 1.4),
        ],
        if (o.readSummary.isNotEmpty) ...[
          const SizedBox(height: 4),
          T(tr('Prescription: {0}').replaceAll('{0}', o.readSummary), size: 14, color: kSub, lh: 1.4),
        ],
        if (o.notes.isNotEmpty) ...[
          const SizedBox(height: 8),
          T(tr('Note: {0}').replaceAll('{0}', o.notes), size: 14, color: kInk2, lh: 1.4),
        ],
      ]),
    );
  }
}

class _PagesButton extends StatelessWidget {
  const _PagesButton({required this.order});
  final StoreOrder order;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RxViewer(orderId: order.id))),
        child: Card2(
          child: Row(children: [
            const Icon(Icons.description_outlined, color: kSapphire),
            const SizedBox(width: 12),
            Expanded(
              child: T(order.fileCount == 1 ? tr('Prescription · 1 page') : tr('Prescription · {0} pages').replaceAll('{0}', '${order.fileCount}'),
                  size: 15, w: 700),
            ),
            const Icon(Icons.chevron_right_rounded, color: kMuted),
          ]),
        ),
      );
}

class _Items extends StatelessWidget {
  const _Items({required this.order});
  final StoreOrder order;

  @override
  Widget build(BuildContext context) => Card2(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const T('Medicines', size: 13, w: 800, color: kSub),
          const SizedBox(height: 8),
          for (final it in order.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(it.name, style: ts(size: 15, w: 700, color: it.available ? kInk : kMuted)),
                    if (it.substituteName.isNotEmpty)
                      T(tr('Generic: {0} · ₹{1}').replaceAll('{0}', it.substituteName).replaceAll('{1}', it.substitutePrice), size: 13, color: kSub),
                  ]),
                ),
                const SizedBox(width: 8),
                T(it.available ? '${it.qty} × ₹${it.price}' : tr('Not available'), size: 14, color: it.available ? kInk2 : kRed),
              ]),
            ),
          const Divider(height: 20),
          Row(children: [
            const Expanded(child: T('Delivery fee', size: 14, color: kSub)),
            T('₹${order.deliveryFee}', size: 14, color: kSub),
          ]),
          const SizedBox(height: 4),
          Row(children: [
            const Expanded(child: T('Total', size: 16, w: 800)),
            T('₹${order.total}', size: 16, w: 800),
          ]),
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
          const Expanded(child: T('Seal code', size: 14, w: 700, color: kGreen)),
          GestureDetector(
            onTap: () => Clipboard.setData(ClipboardData(text: code)),
            child: Text(code, style: ts(size: 22, w: 800, color: kGreen, ls: 0.06)),
          ),
        ]),
      );
}

/// Asks for the pharmacist's name and registration number (remembered on
/// this phone). Returns (name, regNo).
Future<(String, String)?> showVerifySheet(BuildContext context, {String name = '', String regNo = ''}) {
  final n = TextEditingController(text: name);
  final r = TextEditingController(text: regNo);
  return showModalBottomSheet<(String, String)>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(c).bottom),
      child: StatefulBuilder(
        builder: (c, set) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const T('Verify prescription', size: 20, w: 800),
          const SizedBox(height: 6),
          const T('You confirm this is a valid prescription. Your name and registration number are saved with the order.',
              size: 14, lh: 1.4, color: kSub),
          const SizedBox(height: 16),
          _Field(label: 'Pharmacist name', controller: n, onChanged: () => set(() {})),
          const SizedBox(height: 12),
          _Field(label: 'Registration number', controller: r, onChanged: () => set(() {})),
          const SizedBox(height: 20),
          PrimaryButton('Verify',
              enabled: n.text.trim().isNotEmpty && r.text.trim().isNotEmpty, onTap: () => Navigator.of(c).pop((n.text.trim(), r.text.trim()))),
        ]),
      ),
    ),
  );
}

/// Asks why a prescription is rejected. Returns (reasonCode, note).
Future<(String, String)?> showRejectSheet(BuildContext context) {
  final note = TextEditingController();
  var code = '';
  return showModalBottomSheet<(String, String)>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(c).bottom),
      child: StatefulBuilder(
        builder: (c, set) => SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const T('Reject prescription', size: 20, w: 800),
            const SizedBox(height: 6),
            const T('The customer sees the reason and can upload a new prescription.', size: 14, lh: 1.4, color: kSub),
            const SizedBox(height: 8),
            for (final r in rejectReasons)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(code == r.$1 ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                    color: code == r.$1 ? kSapphire : kMuted),
                title: T(r.$2, size: 15, w: 600),
                onTap: () => set(() => code = r.$1),
              ),
            _Field(label: code == 'other' ? 'Note for the customer (needed)' : 'Note for the customer', controller: note, onChanged: () => set(() {})),
            const SizedBox(height: 20),
            PrimaryButton('Reject',
                color: kRed,
                enabled: code.isNotEmpty && (code != 'other' || note.text.trim().isNotEmpty),
                onTap: () => Navigator.of(c).pop((code, note.text.trim()))),
          ]),
        ),
      ),
    ),
  );
}

/// Asks for one line of text (a reason). Returns it, or null.
Future<String?> showTextSheet(BuildContext context, {required String title, required String label, required String action}) {
  final t = TextEditingController();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(c).bottom),
      child: StatefulBuilder(
        builder: (c, set) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          T(title, size: 20, w: 800),
          const SizedBox(height: 16),
          _Field(label: label, controller: t, onChanged: () => set(() {})),
          const SizedBox(height: 20),
          PrimaryButton(action, color: kRed, enabled: t.text.trim().isNotEmpty, onTap: () => Navigator.of(c).pop(t.text.trim())),
        ]),
      ),
    ),
  );
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.controller, required this.onChanged});
  final String label;
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        onChanged: (_) => onChanged(),
        style: ts(size: 15, w: 600),
        decoration: InputDecoration(
          labelText: tr(label),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      );
}

/// Delivery partners to choose from, available ones first. Pops the chosen id.
class RiderPicker extends ConsumerWidget {
  const RiderPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => FutureBuilder<List<Map<String, dynamic>>>(
        future: ref.read(pharmacyRepoProvider).riders(),
        builder: (c, snap) {
          if (snap.hasError) return Padding(padding: const EdgeInsets.all(24), child: T(friendlyError(snap.error), color: kSub));
          final rows = snap.data;
          if (rows == null) return const Padding(padding: EdgeInsets.all(32), child: Center(child: CupertinoActivityIndicator()));
          return SafeArea(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 16), children: [
              const Padding(padding: EdgeInsets.fromLTRB(12, 0, 12, 8), child: T('Choose a rider', size: 20, w: 800)),
              if (rows.isEmpty) const Padding(padding: EdgeInsets.all(16), child: T('No riders right now.', color: kSub)),
              for (final r in rows)
                ListTile(
                  leading: Initials(_initials('${r['name'] ?? ''}'), size: 40),
                  title: Text('${r['name'] ?? ''}', style: ts(size: 15, w: 700)),
                  subtitle: r['mobile'] == null ? null : Text('${r['mobile']}', style: ts(size: 13, color: kSub)),
                  trailing: r['online'] == true
                      ? const Pill('Available', bg: kGreenTint, fg: kGreen)
                      : const Pill('Offline', bg: kMist, fg: kSub),
                  onTap: () => Navigator.of(c).pop(r['id'] is int ? r['id'] as int : int.tryParse('${r['id']}')),
                ),
            ]),
          );
        },
      );

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }
}
