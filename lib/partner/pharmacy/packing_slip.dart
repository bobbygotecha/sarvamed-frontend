import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/data/api_exception.dart';
import '../../core/reporting.dart';
import '../../native/kit/kit.dart';
import '../../native/share/share_files.dart';
import '../partner_layout.dart';
import 'pharmacy_data.dart';
import 'slip_pdf.dart';

final packingSlipProvider = FutureProvider.autoDispose.family<PackingSlip, String>((ref, id) => ref.watch(pharmacyRepoProvider).slip(id));

/// The slip that goes in (or on) the sealed bag: the order number, the
/// customer's first name and area, the medicines, the seal code, and what
/// the rider collects. Sized for 58 or 80 mm thermal rolls or A6, and
/// shared as a PDF (the share sheet prints it; on the counter PC it
/// downloads to print).
class PackingSlipScreen extends ConsumerStatefulWidget {
  const PackingSlipScreen({super.key, required this.orderId, this.store = ''});
  final String orderId;

  /// The store's name, printed at the top.
  final String store;

  @override
  ConsumerState<PackingSlipScreen> createState() => _PackingSlipScreenState();
}

class _PackingSlipScreenState extends ConsumerState<PackingSlipScreen> {
  SlipPaper _paper = SlipPaper.roll80;
  bool _sharing = false;

  Future<void> _share(PackingSlip s) async {
    setState(() => _sharing = true);
    try {
      final bytes = await packingSlipPdf(s, _paper, store: widget.store);
      final name = 'SarvaMed-slip-${s.orderNo}-${_paper.name}.pdf';
      if (!mounted) return;
      if (kIsWeb) {
        await SharePlus.instance.share(ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'application/pdf', name: name)],
        ));
      } else {
        await shareWithFiles(context, text: tr('Packing slip #{0}').replaceAll('{0}', s.orderNo), files: [ShareFile(name, bytes)]);
      }
    } catch (e, st) {
      reportError(e, st, 'packing_slip');
      if (mounted) toast(context, 'Couldn’t make the slip. Please try again.');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(packingSlipProvider(widget.orderId));
    final s = value.valueOrNull;
    return NScreen(
      headerHeight: 84,
      header: TopBar(title: 'Packing slip', titleSize: 19, sub: s == null ? null : '#${s.orderNo}'),
      bottom: s == null
          ? null
          : SheetBar(
              child: PrimaryButton('Share or print', loading: _sharing, icon: const Icon(Icons.print_outlined, color: Colors.white, size: 20), onTap: () => _share(s)),
            ),
      onRefresh: () => ref.refresh(packingSlipProvider(widget.orderId).future),
      slivers: [
        if (s == null)
          box(
            value.hasError
                ? (_missing(value.error)
                    ? const Card2(
                        child: PartnerEmpty(
                          icon: Icons.receipt_long_outlined,
                          title: 'Packing slips aren’t available yet',
                          body: 'Write the seal code on the bag by hand for now.',
                        ),
                      )
                    : LoadError(value.error, onRetry: () => ref.invalidate(packingSlipProvider(widget.orderId))))
                : const SkeletonCard(lines: 6),
            t: 4,
          )
        else ...[
          box(
            PartnerWidth(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Label('PAPER', padding: EdgeInsets.only(left: 4, bottom: 8)),
                Wrap(spacing: 8, children: [
                  for (final p in SlipPaper.values) Choice(p.label, selected: p == _paper, onTap: () => setState(() => _paper = p)),
                ]),
                const SizedBox(height: 18),
                Center(child: SlipPreview(slip: s, paper: _paper, store: widget.store)),
              ]),
            ),
            t: 4,
          ),
        ],
      ],
    );
  }

  static bool _missing(Object? e) => e is ApiException && const {404, 501, 503}.contains(e.status);
}

/// The slip as it prints: black on white, as wide as the paper.
class SlipPreview extends StatelessWidget {
  const SlipPreview({super.key, required this.slip, required this.paper, this.store = ''});
  final PackingSlip slip;
  final SlipPaper paper;
  final String store;

  @override
  Widget build(BuildContext context) {
    final s = slip;
    // 3.8 px a mm keeps 80 mm about as wide as a phone's card.
    final width = paper.widthMm * 3.8;
    final small = paper == SlipPaper.roll58;
    final base = small ? 12.0 : 13.5;
    Widget rule() => Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 8), color: kInk);
    final cash = s.paymentMethod == 'cash';
    return Container(
      width: width,
      padding: EdgeInsets.all(small ? 12 : 16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6), boxShadow: [sh(0, 8, 24, kInk10)]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        T(store.isEmpty ? 'SarvaMed' : store, size: base + 3, w: 800, align: TextAlign.center),
        T('PACKING SLIP', size: base - 2, w: 700, color: kSub, align: TextAlign.center, ls: 0.1),
        rule(),
        Row(children: [
          Expanded(child: T('Order', size: base, color: kInk2)),
          T('#${s.orderNo}', size: base + 2, w: 800),
        ]),
        if (s.createdAt != null) T(slipTime(s.createdAt), size: base - 1.5, color: kSub),
        const SizedBox(height: 6),
        T(s.customerFirstName.isEmpty ? tr('Customer') : s.customerFirstName, size: base + 1, w: 800),
        T([s.area, s.pincode].where((x) => x.isNotEmpty).join(' – '), size: base, color: kInk2),
        rule(),
        for (final i in s.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Text([i.name, if (i.strength.isNotEmpty && !i.name.contains(i.strength)) i.strength].join(' '),
                    style: ts(size: base, w: 600)),
              ),
              const SizedBox(width: 8),
              Text('× ${i.quantity}', style: ts(size: base, w: 800)),
            ]),
          ),
        if (s.items.isEmpty) T('No medicines on this order.', size: base, color: kSub),
        rule(),
        if (s.sealCode.isNotEmpty) ...[
          T('SEAL CODE', size: base - 2, w: 700, color: kSub, align: TextAlign.center, ls: 0.1),
          SelectableText(s.sealCode, textAlign: TextAlign.center, style: ts(size: base + 10, w: 800, ls: 0.06)),
          rule(),
        ],
        T(
          cash
              ? tr('Cash: collect {0}').replaceAll('{0}', rupees(s.amountToCollect))
              : tr('Paid: nothing to collect'),
          size: base + 1,
          w: 800,
          align: TextAlign.center,
        ),
        const SizedBox(height: 6),
        T('Check the seal before handing over.', size: base - 2, color: kSub, align: TextAlign.center),
      ]),
    );
  }
}

/// Opens the packing slip of an order.
Future<void> openPackingSlip(BuildContext context, String orderId, {String store = ''}) =>
    Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => PackingSlipScreen(orderId: orderId, store: store)));
