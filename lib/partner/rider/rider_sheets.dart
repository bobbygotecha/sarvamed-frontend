import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../native/kit/fields.dart';
import '../../native/kit/kit.dart';
import 'rider_api.dart';
import 'rider_outbox.dart';
import 'rider_ui.dart';

/// Asks for the seal code written on the bag, then picks the order up
/// (through the [outbox]: kept and sent later without internet). Null if
/// closed.
Future<RiderSent?> askSealCode(BuildContext context, RiderOutbox outbox, RiderJob job) => showRiderSheet<RiderSent>(
      context,
      title: 'Picked up?',
      subtitle: 'Type the code written on the sealed bag',
      builder: (c, sc) => _CodeForm(
        controller: sc,
        hint: 'SM-7K2Q9',
        label: 'Code on the bag',
        upper: true,
        action: 'Confirm pickup',
        submit: (code, _, __) => outbox.send(RiderAction(kind: RiderActionKind.pickup, orderId: job.id, code: code)),
      ),
    );

/// Asks for the customer's 4-digit code (and the cash, for cash orders),
/// then marks the order delivered. "Customer doesn't have the code?" ends
/// it with [RiderSent.noCode] (the proof sheet comes next).
Future<RiderSent?> askDeliveryCode(BuildContext context, RiderOutbox outbox, RiderJob job) => showRiderSheet<RiderSent>(
      context,
      title: 'Delivered?',
      subtitle: 'Ask the customer for their 4-digit delivery code',
      builder: (c, sc) => _CodeForm(
        controller: sc,
        hint: '4-digit code',
        label: 'Customer’s delivery code',
        digits: 4,
        cash: job.collectsCash ? job.amountToCollect : null,
        action: 'Mark delivered',
        noCode: true,
        submit: (code, took, amount) => outbox.send(
          RiderAction(kind: RiderActionKind.deliver, orderId: job.id, code: code, cashCollected: took, cashAmount: amount),
        ),
      ),
    );

class _CodeForm extends StatefulWidget {
  const _CodeForm({
    required this.controller,
    required this.hint,
    required this.action,
    required this.submit,
    required this.label,
    this.digits,
    this.upper = false,
    this.cash,
    this.noCode = false,
  });

  final ScrollController controller;
  final String hint;

  /// What the box asks for ("Code on the bag").
  final String label;
  final String action;
  final int? digits;
  final bool upper;

  /// The cash due, for cash orders.
  final String? cash;

  /// Offer "Customer doesn't have the code?".
  final bool noCode;
  final Future<RiderSent> Function(String code, bool cashTaken, String? cashAmount) submit;

  @override
  State<_CodeForm> createState() => _CodeFormState();
}

class _CodeFormState extends State<_CodeForm> {
  final _code = TextEditingController();
  final _amount = TextEditingController();
  bool _took = false;
  bool _other = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _amount.dispose();
    super.dispose();
  }

  bool get _ready {
    final code = _code.text.trim();
    if (widget.digits != null ? code.length != widget.digits : code.length < 3) return false;
    if (widget.cash != null && !_took) return false;
    if (widget.cash != null && _other && _amount.text.trim().isEmpty) return false;
    return true;
  }

  Future<void> _go() async {
    if (!_ready || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final sent = await widget.submit(_code.text.trim(), _took, widget.cash != null && _other ? _amount.text.trim() : null);
      if (!mounted) return;
      unawaited(HapticFeedback.mediumImpact());
      Navigator.of(context).pop(sent);
    } catch (e) {
      if (!mounted) return;
      unawaited(HapticFeedback.heavyImpact());
      setState(() {
        _busy = false;
        _error = riderErrorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cash = widget.cash;
    final bottom = MediaQuery.viewInsetsOf(context).bottom > 0 ? MediaQuery.viewInsetsOf(context).bottom : MediaQuery.paddingOf(context).bottom;
    return RiderTextScale(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Flexible(
        child: SheetList(controller: widget.controller, padding: const EdgeInsets.fromLTRB(20, 4, 20, 12), children: [
          // The customer sees this code on their order page in a pale blue
          // card ([DeliveryCodeCard]); the rider types it into the same look.
          Container(
            constraints: const BoxConstraints(minHeight: 84),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: kSky,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _error != null ? kRed : kSky, width: 1.5),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              T(widget.label, size: 13, w: 700, color: kSub, align: TextAlign.center),
              const SizedBox(height: 4),
              Material(
                type: MaterialType.transparency,
                child: TextField(
                  key: const ValueKey('rider-code'),
                  controller: _code,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  keyboardType: widget.digits != null ? TextInputType.number : TextInputType.text,
                  textCapitalization: widget.upper ? TextCapitalization.characters : TextCapitalization.none,
                  inputFormatters: [
                    if (widget.digits != null) FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(widget.digits ?? 16),
                  ],
                  onChanged: (_) => setState(() => _error = null),
                  onSubmitted: (_) => _go(),
                  cursorColor: kSapphire,
                  style: ts(size: 32, w: 800, color: kSapphire, ls: widget.digits != null ? 0.4 : 0.08),
                  decoration: InputDecoration.collapsed(hintText: trn(widget.hint), hintStyle: ts(size: 24, w: 600, color: kHint)),
                ),
              ),
            ]),
          ),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: T(_error!, size: 14, w: 600, color: kRed, lh: 1.4)),
          if (widget.noCode)
            Align(
              alignment: Alignment.center,
              child: RiderLink('Customer doesn’t have the code?', size: 15, onTap: () => Navigator.of(context).pop(const RiderSent(noCode: true))),
            ),
          if (cash != null) ...[
            const SizedBox(height: 16),
            Semantics(
              checked: _took,
              child: Tap(
              onTap: () => setState(() => _took = !_took),
              child: Container(
                constraints: const BoxConstraints(minHeight: 64),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: _took ? kGreenTint : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _took ? kGreen : kAmberLine, width: 1.5),
                ),
                child: Row(children: [
                  // The whole row is the check box (one big target).
                  ExcludeSemantics(child: NCheck(value: _took, size: 28)),
                  const SizedBox(width: 12),
                  Expanded(child: T('I collected ${rupees(cash)} in cash', size: 17, w: 700, color: _took ? kGreen : kAmber)),
                ]),
              ),
            ),
            ),
            if (!_other)
              Align(
                alignment: Alignment.centerLeft,
                child: RiderLink('Took a different amount?', size: 15, onTap: () => setState(() => _other = true)),
              )
            else ...[
              const SizedBox(height: 12),
              NField(
                label: 'Cash you took (₹)',
                controller: _amount,
                hint: cash,
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')), LengthLimitingTextInputFormatter(9)],
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 6),
              const T('The difference is noted for your cash handover.', size: 13, color: kSub),
            ],
          ],
        ]),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 16 + bottom),
        child: PrimaryButton(widget.action, height: 60, enabled: _ready, loading: _busy, onTap: _go),
      ),
    ]));
  }
}

/// The one-time Android tip: allow the app to run in the background so
/// offers and location keep working with the screen off.
Future<void> showBatteryTip(BuildContext context) => showRiderSheet<void>(
      context,
      title: 'Keep deliveries coming',
      subtitle: 'Some phones stop apps in the background to save battery',
      builder: (c, sc) => RiderTextScale(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(
          child: SheetList(controller: sc, padding: const EdgeInsets.fromLTRB(20, 4, 20, 12), children: const [
            _TipStep('1', 'Open Settings, then Apps, then SarvaMed Partner.'),
            _TipStep('2', 'Tap Battery and choose Unrestricted (or “Don’t optimise”).'),
            _TipStep('3', 'On Xiaomi, Oppo, Vivo and Realme also turn on Autostart.'),
          ]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 16 + MediaQuery.paddingOf(c).bottom),
          child: PrimaryButton('Got it', height: 56, onTap: () => Navigator.of(c).pop()),
        ),
      ])),
    );

class _TipStep extends StatelessWidget {
  const _TipStep(this.n, this.text);
  final String n;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: kBlueTint),
            child: T(n, size: 14, w: 800, color: kSapphire),
          ),
          const SizedBox(width: 12),
          Expanded(child: T(text, size: 15, color: kInk2, lh: 1.4)),
        ]),
      );
}
