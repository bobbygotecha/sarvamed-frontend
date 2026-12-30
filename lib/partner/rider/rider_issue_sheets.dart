import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/device/media.dart';
import '../../native/kit/fields.dart';
import '../../native/kit/kit.dart';
import 'rider_api.dart';
import 'rider_outbox.dart';
import 'rider_providers.dart';
import 'rider_theme.dart';
import 'rider_ui.dart';

/// Why a delivery couldn't be made, as the server knows them.
const failReasons = ['not_home', 'wrong_address', 'refused', 'unreachable', 'other'];

String failReasonLabel(String r) => switch (r) {
      'not_home' => 'Customer not home',
      'wrong_address' => 'Wrong address',
      'refused' => 'Customer refused the order',
      'unreachable' => 'Can’t reach the customer',
      _ => 'Something else',
    };

/// Why it was handed over without the code.
const proofReasons = ['customer_no_code', 'other'];

String proofReasonLabel(String r) => r == 'customer_no_code' ? 'Customer doesn’t have the code' : 'Something else';

/// The most photos at the door.
const kRiderMaxPhotos = 3;

/// "Can't deliver": why, a note, and a photo if it helps; then the order
/// goes back to the store and the rider is free. Null if closed.
Future<RiderSent?> askCantDeliver(BuildContext context, RiderJob job) => showRiderSheet<RiderSent>(
      context,
      title: 'Can’t deliver?',
      subtitle: 'Tell the pharmacy what happened. The bag goes back to them.',
      builder: (c, sc) => _IssueForm(controller: sc, job: job, proof: false),
    );

/// "Customer doesn't have the code?": 1 to 3 photos at the door, why, and
/// the cash for cash orders. The store approves it later. Null if closed.
Future<RiderSent?> askProof(BuildContext context, RiderJob job) => showRiderSheet<RiderSent>(
      context,
      title: 'Hand over with a photo',
      subtitle: 'Take a photo of the bag with the customer or at their door',
      builder: (c, sc) => _IssueForm(controller: sc, job: job, proof: true),
    );

class _IssueForm extends ConsumerStatefulWidget {
  const _IssueForm({required this.controller, required this.job, required this.proof});
  final ScrollController controller;
  final RiderJob job;

  /// Proof of delivery (photos needed, cash) rather than a failed delivery.
  final bool proof;

  @override
  ConsumerState<_IssueForm> createState() => _IssueFormState();
}

class _IssueFormState extends ConsumerState<_IssueForm> {
  late String? _reason = widget.proof ? 'customer_no_code' : null;
  final _note = TextEditingController();
  final _amount = TextEditingController();
  final List<PickedPage> _photos = [];
  bool _took = false;
  bool _other = false;
  bool _busy = false;
  bool _camera = false;
  String? _error;

  bool get _cash => widget.proof && widget.job.collectsCash;

  @override
  void dispose() {
    _note.dispose();
    _amount.dispose();
    super.dispose();
  }

  bool get _ready {
    if (_reason == null) return false;
    if (widget.proof && _photos.isEmpty) return false;
    if (_cash && !_took) return false;
    if (_cash && _other && _paise(_amount.text) == null) return false;
    return true;
  }

  static int? _paise(String text) {
    final v = double.tryParse(text.trim());
    return v == null || v < 0 ? null : (v * 100).round();
  }

  Future<void> _takePhoto() async {
    if (_camera || _photos.length >= kRiderMaxPhotos) return;
    setState(() => _camera = true);
    try {
      final p = await ref.read(riderCameraProvider)();
      if (p != null && mounted) setState(() => _photos.add(p));
    } catch (_) {
      if (mounted) setState(() => _error = 'Couldn’t open the camera. Allow it in Settings.');
    } finally {
      if (mounted) setState(() => _camera = false);
    }
  }

  Future<void> _go() async {
    if (!_ready || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final note = _note.text.trim();
    final action = RiderAction(
      kind: widget.proof ? RiderActionKind.proof : RiderActionKind.failed,
      orderId: widget.job.id,
      reason: _reason!,
      note: note.isEmpty ? null : note,
      photos: List.of(_photos),
      cashPaise: _cash ? (_other ? _paise(_amount.text) : _paise(widget.job.amountToCollect)) : null,
    );
    try {
      final sent = await ref.read(riderOutboxProvider).send(action);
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
    final bottom = MediaQuery.viewInsetsOf(context).bottom > 0 ? MediaQuery.viewInsetsOf(context).bottom : MediaQuery.paddingOf(context).bottom;
    final reasons = widget.proof ? proofReasons : failReasons;
    final label = widget.proof ? proofReasonLabel : failReasonLabel;
    final photos = _Photos(
      photos: _photos,
      busy: _camera,
      needed: widget.proof,
      onAdd: _photos.length < kRiderMaxPhotos ? _takePhoto : null,
      onRemove: (p) => setState(() => _photos.remove(p)),
    );
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Flexible(
        child: SheetList(controller: widget.controller, padding: const EdgeInsets.fromLTRB(20, 4, 20, 12), children: [
          if (widget.proof) ...[photos, const SizedBox(height: 18)],
          Label(widget.proof ? 'WHY NO CODE' : 'WHAT HAPPENED'),
          const SizedBox(height: 10),
          for (final r in reasons) RiderChoiceRow(label: label(r), selected: _reason == r, onTap: () => setState(() => _reason = r)),
          const SizedBox(height: 4),
          NField(label: _reason == 'other' ? 'What happened?' : 'Add a note (optional)', controller: _note, maxLines: 2),
          if (!widget.proof) ...[const SizedBox(height: 18), photos],
          if (_cash) ...[
            const SizedBox(height: 18),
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
                    ExcludeSemantics(child: NCheck(value: _took, size: 28)),
                    const SizedBox(width: 12),
                    Expanded(child: T('I collected ${rupees(widget.job.amountToCollect)} in cash', size: 17, w: 700, color: _took ? kGreen : kAmber)),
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
                hint: widget.job.amountToCollect,
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')), LengthLimitingTextInputFormatter(9)],
                onChanged: (_) => setState(() {}),
              ),
            ],
          ],
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: T(_error!, size: 14, w: 600, color: kRed, lh: 1.4)),
        ]),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 16 + bottom),
        child: widget.proof
            ? PrimaryButton('Send for approval', height: 60, enabled: _ready, loading: _busy, onTap: _go)
            : PrimaryButton('Confirm, can’t deliver', height: 60, color: kRed, enabled: _ready, loading: _busy, onTap: _go),
      ),
    ]);
  }
}

/// The photos taken at the door, and the button that takes the next one.
class _Photos extends StatelessWidget {
  const _Photos({required this.photos, required this.busy, required this.needed, required this.onAdd, required this.onRemove});
  final List<PickedPage> photos;
  final bool busy;

  /// At least one is needed (proof of delivery).
  final bool needed;
  final VoidCallback? onAdd;
  final ValueChanged<PickedPage> onRemove;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Label(
          needed ? 'PHOTOS' : 'PHOTO (OPTIONAL)',
          trailing: photos.isEmpty ? null : T('${photos.length} of $kRiderMaxPhotos', size: 13, w: 800, color: kSub),
        ),
        const SizedBox(height: 10),
        if (photos.isNotEmpty) ...[
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final (i, p) in photos.indexed)
              Stack(clipBehavior: Clip.none, children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 92,
                    height: 92,
                    color: kSky,
                    child: RiderTrueColours(
                      child: Image.file(
                        File(p.path),
                        fit: BoxFit.cover,
                        cacheWidth: 276,
                        errorBuilder: (_, __, ___) => const Icon(Icons.photo_rounded, size: 32, color: kSapphire),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: -8,
                  right: -8,
                  child: RiderIconButton(icon: Icons.cancel_rounded, label: 'Remove photo ${i + 1}', color: kInk2, onTap: () => onRemove(p)),
                ),
              ]),
          ]),
          const SizedBox(height: 12),
        ],
        if (onAdd != null)
          BigAction(
            icon: busy ? Icons.hourglass_top_rounded : Icons.photo_camera_rounded,
            label: photos.isEmpty ? 'Take a photo' : 'Take another photo',
            onTap: busy ? () {} : onAdd!,
          ),
      ]);
}
