import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../native/kit/fields.dart';
import '../../native/kit/kit.dart';
import '../../native/kit/scenes.dart' show SwaraEmpty;
import '../partner_layout.dart';
import 'pharmacy_data.dart';

/// How long the customer has to answer, in minutes, and the label.
const quoteValidity = [(30, '30 min'), (60, '1 hour'), (120, '2 hours'), (240, '4 hours')];

/// Writes (or changes) the prices for an order, as a page of the customer
/// app: each medicine a card (from the catalogue or typed in) with its
/// quantity stepper and price; a line can be marked not available (with
/// the reason), get a substitute from the catalogue or a cheaper generic;
/// then the delivery fee and how long the prices stay open. The total and
/// the send button stay in the bar at the bottom. Pops true once sent.
class QuoteEditor extends ConsumerStatefulWidget {
  const QuoteEditor({super.key, required this.order});
  final StoreOrder order;

  @override
  ConsumerState<QuoteEditor> createState() => _QuoteEditorState();
}

class _QuoteEditorState extends ConsumerState<QuoteEditor> {
  // The current lines, else what was read from the prescription.
  late final List<QuoteLine> _lines = _initialLines(widget.order);
  late final _fee = TextEditingController(text: widget.order.items.isEmpty ? '' : _plain(widget.order.deliveryFee));
  int _valid = 120;
  bool _sending = false;
  String? _error;

  static String _plain(String money) => (double.tryParse(money) ?? 0) == 0 ? '' : money;

  static List<QuoteLine> _initialLines(StoreOrder o) {
    if (o.items.isEmpty) return o.readLines;
    final items = o.items;
    final lines = [
      for (final it in items)
        QuoteLine(
          name: it.name,
          medicineId: it.medicineId,
          qty: it.qty,
          price: it.price,
          available: it.available,
          genericName: it.substituteName,
          genericPrice: it.substitutePrice,
          unavailableReason: it.unavailableReason,
          unavailableNote: it.unavailableNote,
        ),
    ];
    for (var i = 0; i < items.length; i++) {
      final of = items[i].substituteFor;
      if (of != null && of >= 0 && of < lines.length && of != i) lines[i].substituteOf = lines[of];
    }
    return lines;
  }

  @override
  void dispose() {
    _fee.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final picked = await showMedicineSearch(context);
    if (picked == null) return;
    setState(() {
      _lines.add(picked);
      _error = null;
    });
  }

  void _remove(QuoteLine l) => setState(() {
        _lines.remove(l);
        // Its substitutes stay, as plain lines.
        for (final x in _lines) {
          if (x.substituteOf == l) x.substituteOf = null;
        }
      });

  Future<void> _substitute(QuoteLine l) async {
    final id = l.medicineId;
    if (id == null) return;
    final s = await showSubstitutes(context, medicineId: id, name: l.name);
    if (s == null || !mounted) return;
    setState(() {
      final at = _lines.indexOf(l);
      // After the original and any substitute it already has.
      var i = at + 1;
      while (i < _lines.length && _lines[i].substituteOf == l) {
        i++;
      }
      _lines.insert(i, QuoteLine(name: s.title, medicineId: s.medicineId, qty: l.qty, price: s.price, mrp: s.mrp, substituteOf: l));
      _error = null;
    });
  }

  Future<void> _unavailable(QuoteLine l) async {
    final r = await showUnavailableSheet(context, name: l.name, code: l.unavailableReason, note: l.unavailableNote);
    if (r == null || !mounted) return;
    setState(() {
      l
        ..available = false
        ..unavailableReason = r.$1
        ..unavailableNote = r.$2;
      _error = null;
    });
  }

  String? _problem() {
    if (_lines.isEmpty) return 'Add at least one medicine.';
    if (!_lines.any((l) => l.available)) return 'At least one medicine must be available.';
    for (final l in _lines) {
      if (l.name.trim().isEmpty) return 'Every line needs a medicine name.';
      if (l.available && paiseOf(l.price) <= 0) return tr('Enter a price for {0}.').replaceAll('{0}', l.name);
    }
    return null;
  }

  Future<void> _send() async {
    final p = _problem();
    if (p != null) {
      HapticFeedback.heavyImpact();
      setState(() => _error = p);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(pharmacyRepoProvider).quote(widget.order.id, lines: _lines, deliveryFee: _fee.text, validMinutes: _valid);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final total = quoteTotalPaise(_lines, _fee.text);
    final medicines = total - paiseOf(_fee.text);
    final who = o.patientName.isEmpty ? tr('Patient') : o.patientName;
    return NScreen(
      headerHeight: 84,
      header: TopBar(
        title: o.status == 'quoted' ? 'Change prices' : 'Send prices',
        titleSize: 19,
        sub: '#${o.shortId} · $who',
      ),
      bottom: SheetBar(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_error != null) ...[
            T(_error!, size: 13, w: 600, color: kRed, lh: 1.4),
            const SizedBox(height: 10),
          ],
          Row(children: [
            const Expanded(child: T('Total for the customer', size: 15, w: 700, color: kInk2)),
            T(rupees(total), size: 18, w: 800),
          ]),
          const SizedBox(height: 12),
          PrimaryButton('Send to customer', loading: _sending, onTap: _send),
        ]),
      ),
      slivers: [
        box(
          PartnerWidth(
            child: VStack(gap: 12, [
              if (_lines.isEmpty)
                const Card2(
                  child: PartnerEmpty(
                    icon: Icons.medication_outlined,
                    title: 'No medicines yet',
                    body: 'Add each medicine on the prescription from the catalogue, or type it in.',
                  ),
                ),
              if (o.items.isEmpty && _lines.isNotEmpty)
                Card2(
                  color: kBlueTint,
                  shadow: null,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.auto_awesome_outlined, size: 18, color: kSapphire),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const T('Filled in from the prescription. Check every line before sending.', size: 13, color: kInk2, lh: 1.4),
                        if (o.readSummary.isNotEmpty) T(o.readSummary, size: 12, color: kSub),
                      ]),
                    ),
                  ]),
                ),
              if (_lines.isNotEmpty) Label('MEDICINES · ${_lines.length}', padding: const EdgeInsets.only(left: 4, top: 4)),
              for (final l in _lines)
                QuoteLineCard(
                  key: ObjectKey(l),
                  line: l,
                  onChanged: () => setState(() {
                    _error = null;
                    // A substitute only stands in for a line that can't be given.
                    for (final x in _lines) {
                      if (x.substituteOf != null && x.substituteOf!.available) x.substituteOf = null;
                    }
                  }),
                  onRemove: () => _remove(l),
                  onUnavailable: () => _unavailable(l),
                  // Only for a line that can't be given, one substitute each.
                  onSubstitute: l.available || l.medicineId == null || l.substituteOf != null || _lines.any((x) => x.substituteOf == l)
                      ? null
                      : () => _substitute(l),
                ),
              SecondaryButton('Add medicine', icon: const Icon(Icons.add_rounded, color: kSapphire), onTap: _add),
              const SizedBox(height: 4),
              Label('DELIVERY AND TIME', padding: const EdgeInsets.only(left: 4, top: 4)),
              Card2(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    const Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        T('Delivery fee', size: 15, w: 700),
                        T('Leave empty for free delivery', size: 12, color: kMuted),
                      ]),
                    ),
                    SizedBox(width: 120, child: MoneyBox(controller: _fee, hint: '0', label: 'Delivery fee', onChanged: () => setState(() {}))),
                  ]),
                  Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 14), color: kLine),
                  const T('Prices stay open for', size: 15, w: 700),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final v in quoteValidity) Choice(v.$2, selected: _valid == v.$1, onTap: () => setState(() => _valid = v.$1)),
                  ]),
                ]),
              ),
              Card2(
                child: Column(children: [
                  _sum('Medicines', rupees(medicines)),
                  const SizedBox(height: 8),
                  _sum('Delivery fee', paiseOf(_fee.text) == 0 ? tr('Free') : rupees(paiseOf(_fee.text))),
                  Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: kLine),
                  Row(children: [
                    const Expanded(child: T('Total', size: 16, w: 800)),
                    T(rupees(total), size: 16, w: 800),
                  ]),
                ]),
              ),
            ]),
          ),
          t: 4,
        ),
      ],
    );
  }

  static Widget _sum(String label, String value) => Row(children: [
        Expanded(child: T(label, size: 14, color: kInk2)),
        T(value, size: 14, w: 600, color: kInk2),
      ]);
}

/// One medicine of the quote as a card: its name and where it came from,
/// the quantity stepper, the price each and the line total; or why it is
/// not available. Its actions: not available, a substitute, a generic.
class QuoteLineCard extends StatefulWidget {
  const QuoteLineCard({
    super.key,
    required this.line,
    required this.onChanged,
    required this.onRemove,
    required this.onUnavailable,
    this.onSubstitute,
  });
  final QuoteLine line;
  final VoidCallback onChanged;
  final VoidCallback onRemove;
  final VoidCallback onUnavailable;

  /// Null when the line has no catalogue medicine (or is a substitute).
  final VoidCallback? onSubstitute;

  @override
  State<QuoteLineCard> createState() => _QuoteLineCardState();
}

class _QuoteLineCardState extends State<QuoteLineCard> {
  late final _price = TextEditingController(text: widget.line.price);
  late final _genericName = TextEditingController(text: widget.line.genericName);
  late final _genericPrice = TextEditingController(text: widget.line.genericPrice);
  late bool _showGeneric = widget.line.genericName.isNotEmpty;

  @override
  void dispose() {
    _price.dispose();
    _genericName.dispose();
    _genericPrice.dispose();
    super.dispose();
  }

  void _qty(int d) {
    final q = widget.line.qty + d;
    if (q < 1 || q > 1000) return;
    HapticFeedback.selectionClick();
    widget.line.qty = q;
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.line;
    final from = l.substituteOf != null
        ? tr('Substitute for {0}').replaceAll('{0}', l.substituteOf!.name)
        : tr(l.medicineId != null ? 'From the catalogue' : 'Typed in');
    final lineTotal = paiseOf(l.price) * l.qty;
    return Card2(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
      color: l.available ? Colors.white : kPaper,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: l.available ? (l.substituteOf != null ? kGreenTint : kBlueTint) : kMist, borderRadius: BorderRadius.circular(12)),
            child: Center(
              child: l.substituteOf != null
                  ? Icon(Icons.swap_horiz_rounded, size: 20, color: l.available ? kGreen : kFaint)
                  : Sv('k10f0a7', size: 22, color: l.available ? kSapphire : kFaint),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.name, style: ts(size: 16, w: 800, color: l.available ? kInk : kMuted)),
              T(from, size: 12, color: kMuted),
            ]),
          ),
          Tooltip(
            message: tr('Remove'),
            child: Tap(
              scale: 0.9,
              label: 'Remove',
              onTap: widget.onRemove,
              child: const SizedBox(width: 40, height: 40, child: Icon(Icons.close_rounded, size: 20, color: kMuted)),
            ),
          ),
        ]),
        if (l.available) ...[
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(children: [
              QtyStepper(value: l.qty, onLess: () => _qty(-1), onMore: () => _qty(1)),
              const SizedBox(width: 10),
              Expanded(
                child: MoneyBox(
                  controller: _price,
                  label: 'Price each',
                  hint: 'Price each',
                  onChanged: () {
                    l.price = _price.text.trim();
                    widget.onChanged();
                  },
                ),
              ),
            ]),
          ),
          if (lineTotal > 0 || l.mrp.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 8, 8, 0),
              child: Row(children: [
                Expanded(child: l.mrp.isEmpty ? const SizedBox.shrink() : T(tr('MRP ₹{0}').replaceAll('{0}', l.mrp), size: 12, color: kMuted, ellipsis: true)),
                if (lineTotal > 0)
                  Flexible(
                    flex: 3,
                    child: T(tr('{0} × ₹{1} = {2}').replaceAll('{0}', '${l.qty}').replaceAll('{1}', l.price).replaceAll('{2}', rupees(lineTotal)),
                        size: 13, w: 700, color: kInk2, align: TextAlign.end, ellipsis: true),
                  ),
              ]),
            ),
          if (_showGeneric) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(children: [
                Expanded(flex: 3, child: _TextBox(controller: _genericName, hint: 'Generic name', onChanged: () {
                  l.genericName = _genericName.text;
                  widget.onChanged();
                })),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: MoneyBox(
                    controller: _genericPrice,
                    label: 'Generic price',
                    hint: 'Price',
                    onChanged: () {
                      l.genericPrice = _genericPrice.text.trim();
                      widget.onChanged();
                    },
                  ),
                ),
              ]),
            ),
          ],
        ] else ...[
          const SizedBox(height: 10),
          Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(color: kRedTint, borderRadius: BorderRadius.circular(12)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.remove_shopping_cart_outlined, size: 18, color: kRed),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T(
                      l.unavailableReason.isEmpty
                          ? tr('Not available')
                          : tr('Not available: {0}').replaceAll('{0}', unavailableReasonLabel(l.unavailableReason)),
                      size: 13,
                      w: 700,
                      color: kRed),
                  if (l.unavailableNote.trim().isNotEmpty) T(l.unavailableNote.trim(), size: 13, color: kInk2, lh: 1.35),
                  const T('The customer sees this line as not available.', size: 12, color: kSub),
                ]),
              ),
            ]),
          ),
        ],
        const SizedBox(height: 4),
        Wrap(spacing: 4, children: [
          if (l.available)
            LinkButton('Not available', size: 14, color: kRed, onTap: widget.onUnavailable)
          else
            LinkButton('Mark available', size: 14, onTap: () {
              l
                ..available = true
                ..unavailableReason = ''
                ..unavailableNote = '';
              widget.onChanged();
            }),
          if (widget.onSubstitute != null) LinkButton('Offer a substitute', size: 14, onTap: widget.onSubstitute),
          if (l.available && !_showGeneric && l.substituteOf == null)
            LinkButton('Offer a generic', size: 14, onTap: () => setState(() => _showGeneric = true)),
        ]),
      ]),
    );
  }
}

/// − quantity +, as a soft pill.
class QtyStepper extends StatelessWidget {
  const QtyStepper({super.key, required this.value, required this.onLess, required this.onMore});
  final int value;
  final VoidCallback onLess;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String tip, VoidCallback onTap, bool enabled) => Tooltip(
          message: tr(tip),
          child: Tap(
            scale: 0.88,
            label: tip,
            haptic: false,
            onTap: enabled ? onTap : null,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: enabled ? [sh(0, 1, 3, kInk10)] : null),
              child: Icon(icon, size: 18, color: enabled ? kSapphire : kFaint),
            ),
          ),
        );
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(color: kField, borderRadius: BorderRadius.circular(22), border: Border.all(color: kBorder)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        button(Icons.remove_rounded, 'Less', onLess, value > 1),
        SizedBox(
          width: 40,
          child: Semantics(label: tr('Quantity {0}').replaceAll('{0}', '$value'), child: T('$value', size: 16, w: 800, align: TextAlign.center)),
        ),
        button(Icons.add_rounded, 'More', onMore, value < 1000),
      ]),
    );
  }
}

/// A rupee amount in a white rounded box (the customer fields' look).
class MoneyBox extends StatelessWidget {
  const MoneyBox({super.key, required this.controller, required this.onChanged, required this.label, this.hint});
  final TextEditingController controller;
  final VoidCallback onChanged;
  final String label;
  final String? hint;

  @override
  Widget build(BuildContext context) => Semantics(
        label: tr(label),
        textField: true,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kBorder, width: 1.5)),
          child: Row(children: [
            const T('₹', size: 15, w: 700, color: kSub),
            const SizedBox(width: 6),
            Expanded(
              child: Material(
                type: MaterialType.transparency,
                child: TextField(
                  scrollPadding: kFieldScrollPadding,
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')), LengthLimitingTextInputFormatter(9)],
                  onChanged: (_) => onChanged(),
                  cursorColor: kSapphire,
                  style: ts(size: 15, w: 700),
                  decoration: InputDecoration.collapsed(hintText: trn(hint), hintStyle: ts(size: 14, color: kMuted)),
                ),
              ),
            ),
          ]),
        ),
      );
}

class _TextBox extends StatelessWidget {
  const _TextBox({required this.controller, required this.hint, required this.onChanged});
  final TextEditingController controller;
  final String hint;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kBorder, width: 1.5)),
        child: Material(
          type: MaterialType.transparency,
          child: TextField(
            scrollPadding: kFieldScrollPadding,
            controller: controller,
            onChanged: (_) => onChanged(),
            cursorColor: kSapphire,
            textCapitalization: TextCapitalization.words,
            style: ts(size: 15, w: 600),
            decoration: InputDecoration.collapsed(hintText: tr(hint), hintStyle: ts(size: 14, color: kMuted)),
          ),
        ),
      );
}

/// Asks why a medicine is not available: out of stock, discontinued, needs
/// a new prescription, or other (with a note). Returns (code, note).
Future<(String, String)?> showUnavailableSheet(BuildContext context, {required String name, String code = '', String note = ''}) {
  final t = TextEditingController(text: note);
  var picked = code;
  String? problem;
  return showAppSheet<(String, String)>(
    context,
    title: 'Not available',
    subtitle: tr('Why can’t you give {0}? The customer sees the reason.').replaceAll('{0}', name),
    builder: (c, sc) => StatefulBuilder(
      builder: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: SheetList(controller: sc, padding: const EdgeInsets.fromLTRB(20, 4, 20, 12), children: [
            NGroup(inset: 16, [
              for (final r in unavailableReasons)
                NRow(
                  title: r.$2,
                  trailing: NRadio(value: picked == r.$1),
                  onTap: () => set(() {
                    picked = r.$1;
                    problem = null;
                  }),
                ),
            ]),
            const SizedBox(height: 14),
            NField(label: picked == 'other' ? 'Note for the customer (needed)' : 'Note for the customer', controller: t, maxLines: 2),
            if (problem != null) ...[const SizedBox(height: 10), T(problem!, size: 13, w: 600, color: kRed)],
          ]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
              20, 8, 20, 16 + (MediaQuery.viewInsetsOf(c).bottom > 0 ? MediaQuery.viewInsetsOf(c).bottom : MediaQuery.paddingOf(c).bottom)),
          child: PrimaryButton('Mark not available', onTap: () {
            if (picked.isEmpty) {
              HapticFeedback.heavyImpact();
              set(() => problem = 'Choose a reason.');
              return;
            }
            if (picked == 'other' && t.text.trim().isEmpty) {
              HapticFeedback.heavyImpact();
              set(() => problem = 'Add a note for the customer.');
              return;
            }
            Navigator.of(c).pop((picked, t.text.trim()));
          }),
        ),
      ]),
    ),
  );
}

/// The catalogue's substitutes for a medicine (same salt and strength),
/// cheapest first. Returns the one picked.
Future<Substitute?> showSubstitutes(BuildContext context, {required int medicineId, required String name}) => showAppSheet<Substitute>(
      context,
      title: 'Offer a substitute',
      subtitle: tr('Same medicine as {0}, from the catalogue. Cheapest first.').replaceAll('{0}', name),
      builder: (c, sc) => _SubstituteList(medicineId: medicineId, controller: sc),
    );

class _SubstituteList extends ConsumerStatefulWidget {
  const _SubstituteList({required this.medicineId, required this.controller});
  final int medicineId;
  final ScrollController controller;

  @override
  ConsumerState<_SubstituteList> createState() => _SubstituteListState();
}

class _SubstituteListState extends ConsumerState<_SubstituteList> {
  late Future<List<Substitute>> _rows = ref.read(pharmacyRepoProvider).substitutes(widget.medicineId);

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Substitute>>(
        future: _rows,
        builder: (c, snap) {
          final List<Widget> body;
          if (snap.hasError) {
            final missing = snap.error is ApiException && const {404, 501, 503}.contains((snap.error as ApiException).status);
            body = [
              if (missing)
                const PartnerEmpty(
                  icon: Icons.swap_horiz_rounded,
                  title: 'Substitutes aren’t available yet',
                  body: 'Use “Offer a generic” on the line to type one in.',
                )
              else
                LoadError(snap.error, onRetry: () => setState(() => _rows = ref.read(pharmacyRepoProvider).substitutes(widget.medicineId))),
            ];
          } else if (!snap.hasData) {
            body = const [Padding(padding: EdgeInsets.all(24), child: CupertinoActivityIndicator())];
          } else if (snap.data!.isEmpty) {
            body = const [
              PartnerEmpty(
                icon: Icons.swap_horiz_rounded,
                title: 'No substitutes in the catalogue',
                body: 'Use “Offer a generic” on the line to type one in.',
              ),
            ];
          } else {
            final rows = snap.data!;
            body = [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                _SubstituteCard(s: rows[i], cheapest: i == 0 && rows.length > 1, onTap: () => Navigator.of(c).pop(rows[i])),
              ],
            ];
          }
          return SheetList(controller: widget.controller, padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: body);
        },
      );
}

class _SubstituteCard extends StatelessWidget {
  const _SubstituteCard({required this.s, required this.cheapest, required this.onTap});
  final Substitute s;
  final bool cheapest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final about = [s.manufacturer, s.form].where((x) => x.isNotEmpty).join(' · ');
    final saving = paiseOf(s.mrp) > paiseOf(s.price) && paiseOf(s.price) > 0;
    return Tap(
      scale: 0.98,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: softShadow),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: kGreenTint, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.swap_horiz_rounded, size: 20, color: kGreen),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.title, style: ts(size: 15, w: 700)),
              if (about.isNotEmpty) T(about, size: 13, color: kSub, ellipsis: true),
              if (cheapest || s.rxRequired) ...[
                const SizedBox(height: 4),
                Wrap(spacing: 6, children: [
                  if (cheapest) const Pill('Cheapest', bg: kGreenTint, fg: kGreen, size: 11, h: 22, padX: 8, w: 800),
                  if (s.rxRequired) const Pill('Rx', bg: kBlueTint, fg: kSapphire, size: 11, h: 22, padX: 8, w: 800),
                ]),
              ],
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (s.price.isNotEmpty) T('₹${s.price}', size: 15, w: 800),
            if (saving) T('₹${s.mrp}', size: 12, color: kMuted, decoration: TextDecoration.lineThrough),
          ]),
        ]),
      ),
    );
  }
}

/// Finds a medicine in the catalogue, or takes the name as typed: the
/// customer app's search sheet (a glass search field over cards).
Future<QuoteLine?> showMedicineSearch(BuildContext context) => showAppSheet<QuoteLine>(
      context,
      full: true,
      title: 'Add medicine',
      builder: (_, sc) => MedicineSearch(controller: sc),
    );

class MedicineSearch extends ConsumerStatefulWidget {
  const MedicineSearch({super.key, this.controller});

  /// The sheet's scroll controller.
  final ScrollController? controller;

  @override
  ConsumerState<MedicineSearch> createState() => _MedicineSearchState();
}

class _MedicineSearchState extends ConsumerState<MedicineSearch> {
  final _q = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _rows = const [];
  bool _loading = false;
  bool _failed = false;

  /// The text the last finished search was for.
  String _searched = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _changed(String text) {
    _debounce?.cancel();
    setState(() {});
    if (text.trim().length < 2) {
      setState(() => _rows = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      if (!mounted) return;
      setState(() => _loading = true);
      try {
        final rows = await ref.read(pharmacyRepoProvider).searchMedicines(text.trim());
        if (mounted && _q.text.trim() == text.trim()) {
          setState(() {
            _rows = rows;
            _failed = false;
            _searched = text.trim();
          });
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            _rows = const [];
            _failed = true;
            _searched = text.trim();
          });
        }
      } finally {
        if (mounted) setState(() => _loading = false);
      }
    });
  }

  Widget _card({required Widget leading, required String title, String? sub, Widget? trailing, required VoidCallback onTap}) => Tap(
        scale: 0.98,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: softShadow),
          child: Row(children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: ts(size: 15, w: 700)),
                if (sub != null && sub.isNotEmpty) Text(sub, style: ts(size: 13, color: kSub)),
              ]),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing],
          ]),
        ),
      );

  static Widget _tile(Widget icon, {Color bg = kBlueTint}) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        child: Center(child: icon),
      );

  @override
  Widget build(BuildContext context) {
    final typed = _q.text.trim();
    const searchH = 48.0, fade = 28.0, top = searchH + 12;
    final search = LiquidGlass(
      height: searchH,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: [
        const Icon(Icons.search_rounded, size: 20, color: kMuted),
        const SizedBox(width: 10),
        Expanded(
          child: Material(
            type: MaterialType.transparency,
            child: TextField(
              controller: _q,
              autofocus: true,
              scrollPadding: kFieldScrollPadding,
              onChanged: _changed,
              cursorColor: kSapphire,
              textInputAction: TextInputAction.search,
              style: ts(size: 16, w: 600),
              decoration: InputDecoration.collapsed(hintText: tr('Search the catalogue'), hintStyle: ts(size: 16, color: kMuted)),
            ),
          ),
        ),
        if (_loading) const CupertinoActivityIndicator(radius: 9),
      ]),
    );
    final children = <Widget>[
      if (typed.length < 2 && _rows.isEmpty)
        const SwaraEmpty('Search the catalogue', body: 'Type at least 2 letters of the medicine name.'),
      if (_failed && _searched == typed && !_loading)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Column(children: [
            const T('Couldn’t search the catalogue. You can still add the name as typed.', size: 14, color: kSub, align: TextAlign.center),
            LinkButton('Try again', size: 14, onTap: () => _changed(_q.text)),
          ]),
        ),
      if (!_failed && !_loading && typed.length >= 2 && _searched == typed && _rows.isEmpty)
        const Padding(
          padding: EdgeInsets.fromLTRB(8, 4, 8, 8),
          child: T('Not in the catalogue. Add it as typed.', size: 14, color: kSub, align: TextAlign.center),
        ),
      if (typed.isNotEmpty)
        _card(
          leading: _tile(const Icon(Icons.edit_outlined, size: 20, color: kSapphire)),
          title: tr('Add “{0}” as typed').replaceAll('{0}', typed),
          sub: tr('Not from the catalogue'),
          onTap: () => Navigator.of(context).pop(QuoteLine(name: typed)),
        ),
      for (final m in _rows)
        _card(
          leading: _tile(const Sv('k10f0a7', size: 22, color: kSapphire)),
          title: '${m['name'] ?? ''}',
          sub: [m['strength'], m['packSize']].where((x) => x != null && '$x'.isNotEmpty).join(' · '),
          trailing: m['price'] == null
              ? null
              : Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  T('₹${m['price']}', size: 15, w: 800),
                  if (m['mrp'] != null && '${m['mrp']}' != '${m['price']}')
                    T('₹${m['mrp']}', size: 12, color: kMuted, decoration: TextDecoration.lineThrough),
                ]),
          onTap: () => Navigator.of(context).pop(QuoteLine(
            name: '${m['name'] ?? ''}',
            medicineId: m['id'] is int ? m['id'] as int : int.tryParse('${m['id']}'),
            price: '${m['price'] ?? ''}',
            mrp: '${m['mrp'] ?? ''}',
          )),
        ),
    ];
    return Stack(children: [
      Positioned.fill(
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, (top - 10) / r.height, (top + fade) / r.height, 1],
            colors: const [Colors.transparent, Colors.transparent, Colors.black, Colors.black],
          ).createShader(r),
          child: ListView.separated(
            controller: widget.controller,
            padding: EdgeInsets.fromLTRB(kPad, top + 4, kPad, MediaQuery.viewInsetsOf(context).bottom + 24),
            itemCount: children.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) => children[i],
          ),
        ),
      ),
      Positioned(left: kPad, right: kPad, top: 0, child: search),
    ]);
  }
}
