import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../native/kit/kit.dart';
import '../partner_layout.dart';
import 'pharmacy_data.dart';

/// How long the customer has to answer, in minutes, and the label.
const quoteValidity = [(30, '30 min'), (60, '1 hour'), (120, '2 hours'), (240, '4 hours')];

/// Writes (or changes) the prices for an order: medicines from the
/// catalogue or typed in, quantity, price, not available, a cheaper generic,
/// the delivery fee and how long the prices stay open. Pops true once sent.
class QuoteEditor extends ConsumerStatefulWidget {
  const QuoteEditor({super.key, required this.order});
  final StoreOrder order;

  @override
  ConsumerState<QuoteEditor> createState() => _QuoteEditorState();
}

class _QuoteEditorState extends ConsumerState<QuoteEditor> {
  // The current lines, else what was read from the prescription.
  late final List<QuoteLine> _lines = widget.order.items.isEmpty ? widget.order.readLines : [
    for (final it in widget.order.items)
      QuoteLine(
        name: it.name,
        medicineId: it.medicineId,
        qty: it.qty,
        price: it.price,
        available: it.available,
        genericName: it.substituteName,
        genericPrice: it.substitutePrice,
      ),
  ];
  late final _fee = TextEditingController(text: widget.order.items.isEmpty ? '' : _plain(widget.order.deliveryFee));
  int _valid = 120;
  bool _sending = false;
  String? _error;

  static String _plain(String money) => (double.tryParse(money) ?? 0) == 0 ? '' : money;

  @override
  void dispose() {
    _fee.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final picked = await showMedicineSearch(context);
    if (picked == null) return;
    setState(() => _lines.add(picked));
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
    final total = quoteTotalPaise(_lines, _fee.text);
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: kInk,
        title: T(widget.order.status == 'quoted' ? 'Change prices' : 'Send prices', size: 18, w: 800),
      ),
      body: PartnerWidth(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
        if (_lines.isEmpty)
          const PartnerEmpty(
            icon: Icons.medication_outlined,
            title: 'No medicines yet',
            body: 'Add each medicine on the prescription from the catalogue, or type it in.',
          ),
        if (widget.order.items.isEmpty && _lines.isNotEmpty) ...[
          const T('Filled in from the prescription. Check every line before sending.', size: 13, color: kSub, lh: 1.4),
          const SizedBox(height: 10),
        ],
        for (var i = 0; i < _lines.length; i++) ...[
          _LineCard(
            key: ObjectKey(_lines[i]),
            line: _lines[i],
            onChanged: () => setState(() {}),
            onRemove: () => setState(() => _lines.removeAt(i)),
          ),
          const SizedBox(height: 10),
        ],
        SecondaryButton('Add medicine', icon: const Icon(Icons.add_rounded, color: kSapphire), onTap: _add),
        const SizedBox(height: 16),
        Card2(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(child: T('Delivery fee', size: 15, w: 700)),
              SizedBox(
                width: 110,
                child: _MoneyField(controller: _fee, hint: '0', onChanged: () => setState(() {})),
              ),
            ]),
            const SizedBox(height: 14),
            const T('Prices stay open for', size: 13, w: 800, color: kSub),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              for (final v in quoteValidity)
                ChoiceChip(label: Text(tr(v.$2)), selected: _valid == v.$1, onSelected: (_) => setState(() => _valid = v.$1)),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
        Row(children: [
          const Expanded(child: T('Total for the customer', size: 16, w: 800)),
          T(rupees(total), size: 18, w: 800),
        ]),
        if (_error != null) ...[
          const SizedBox(height: 12),
          T(_error!, size: 14, color: kRed, lh: 1.4),
        ],
        const SizedBox(height: 20),
        PrimaryButton('Send to customer', loading: _sending, onTap: _send),
      ])),
    );
  }
}

class _LineCard extends StatefulWidget {
  const _LineCard({super.key, required this.line, required this.onChanged, required this.onRemove});
  final QuoteLine line;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  State<_LineCard> createState() => _LineCardState();
}

class _LineCardState extends State<_LineCard> {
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
    widget.line.qty = q;
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.line;
    return Card2(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.name, style: ts(size: 16, w: 800, color: l.available ? kInk : kMuted)),
              T(l.medicineId != null ? 'From the catalogue' : 'Typed in', size: 12, color: kMuted),
            ]),
          ),
          IconButton(tooltip: tr('Remove'), icon: const Icon(Icons.close_rounded, color: kMuted), onPressed: widget.onRemove),
        ]),
        Row(children: [
          const T('Available', size: 14, w: 600, color: kInk2),
          const SizedBox(width: 8),
          NSwitch(
            value: l.available,
            onChanged: (v) {
              l.available = v;
              widget.onChanged();
            },
          ),
        ]),
        if (l.available) ...[
          const SizedBox(height: 6),
          Row(children: [
            IconButton(tooltip: tr('Less'), icon: const Icon(Icons.remove_circle_outline_rounded), onPressed: () => _qty(-1)),
            T('${l.qty}', size: 16, w: 800),
            IconButton(tooltip: tr('More'), icon: const Icon(Icons.add_circle_outline_rounded), onPressed: () => _qty(1)),
            const SizedBox(width: 8),
            Expanded(
              child: _MoneyField(
                controller: _price,
                label: 'Price each',
                onChanged: () {
                  l.price = _price.text.trim();
                  widget.onChanged();
                },
              ),
            ),
            const SizedBox(width: 8),
          ]),
          if (!_showGeneric)
            LinkButton('Offer a generic', size: 14, onTap: () => setState(() => _showGeneric = true))
          else ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(children: [
                Expanded(
                  flex: 3,
                  child: _TextField(
                    controller: _genericName,
                    label: 'Generic name',
                    onChanged: () {
                      l.genericName = _genericName.text;
                      widget.onChanged();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: _MoneyField(
                    controller: _genericPrice,
                    label: 'Generic price',
                    onChanged: () {
                      l.genericPrice = _genericPrice.text.trim();
                      widget.onChanged();
                    },
                  ),
                ),
              ]),
            ),
          ],
        ] else
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: T('Shown to the customer as not available.', size: 13, color: kSub),
          ),
      ]),
    );
  }
}

class _MoneyField extends StatelessWidget {
  const _MoneyField({required this.controller, required this.onChanged, this.label, this.hint});
  final TextEditingController controller;
  final VoidCallback onChanged;
  final String? label;
  final String? hint;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')), LengthLimitingTextInputFormatter(9)],
        onChanged: (_) => onChanged(),
        style: ts(size: 15, w: 700),
        decoration: InputDecoration(
          labelText: trn(label),
          hintText: hint,
          prefixText: '₹ ',
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
}

class _TextField extends StatelessWidget {
  const _TextField({required this.controller, required this.label, required this.onChanged});
  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        onChanged: (_) => onChanged(),
        style: ts(size: 15, w: 600),
        decoration: InputDecoration(labelText: tr(label), isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
      );
}

/// Finds a medicine in the catalogue, or takes the name as typed.
Future<QuoteLine?> showMedicineSearch(BuildContext context) => showModalBottomSheet<QuoteLine>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const FractionallySizedBox(heightFactor: 0.85, child: MedicineSearch()),
    );

class MedicineSearch extends ConsumerStatefulWidget {
  const MedicineSearch({super.key});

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

  @override
  Widget build(BuildContext context) {
    final typed = _q.text.trim();
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const T('Add medicine', size: 20, w: 800),
        const SizedBox(height: 12),
        CupertinoSearchTextField(controller: _q, autofocus: true, placeholder: tr('Search the catalogue'), onChanged: _changed),
        if (_loading) const Padding(padding: EdgeInsets.all(12), child: CupertinoActivityIndicator()),
        Expanded(
          child: ListView(children: [
            if (typed.length < 2 && _rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: T('Type at least 2 letters of the medicine name.', size: 14, color: kSub, align: TextAlign.center),
              ),
            if (_failed && _searched == typed && !_loading)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(children: [
                  const T('Couldn’t search the catalogue. You can still add the name as typed.', size: 14, color: kSub, align: TextAlign.center),
                  LinkButton('Try again', size: 14, onTap: () => _changed(_q.text)),
                ]),
              ),
            if (!_failed && !_loading && typed.length >= 2 && _searched == typed && _rows.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: T('Not in the catalogue. Add it as typed.', size: 14, color: kSub, align: TextAlign.center),
              ),
            if (typed.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.edit_outlined, color: kSapphire),
                title: T(tr('Add “{0}” as typed').replaceAll('{0}', typed), size: 15, w: 700),
                onTap: () => Navigator.of(context).pop(QuoteLine(name: typed)),
              ),
            for (final m in _rows)
              ListTile(
                title: Text('${m['name'] ?? ''}', style: ts(size: 15, w: 700)),
                subtitle: Text([m['strength'], m['packSize']].where((x) => x != null && '$x'.isNotEmpty).join(' · '), style: ts(size: 13, color: kSub)),
                trailing: m['price'] == null ? null : Text('₹${m['price']}', style: ts(size: 14, w: 700)),
                onTap: () => Navigator.of(context).pop(QuoteLine(
                  name: '${m['name'] ?? ''}',
                  medicineId: m['id'] is int ? m['id'] as int : int.tryParse('${m['id']}'),
                  price: '${m['price'] ?? ''}',
                )),
              ),
          ]),
        ),
      ]),
    );
  }
}
