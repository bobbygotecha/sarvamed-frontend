import 'dart:async';

import 'package:flutter/material.dart';

import '../../native/kit/fields.dart';
import '../../native/kit/kit.dart';
import 'rider_api.dart';
import 'rider_ui.dart';

/// A delivery the server offered me: where from, where to, the cash, a
/// countdown, a big Accept and a Decline. Tells [onExpired] once when the
/// time runs out.
class OfferCard extends StatefulWidget {
  const OfferCard({
    super.key,
    required this.job,
    required this.now,
    required this.onAccept,
    required this.onDecline,
    required this.onExpired,
    this.away,
    this.busy = false,
  });

  final RiderJob job;

  /// The clock (tests and goldens fix it).
  final DateTime Function() now;
  final Future<void> Function() onAccept;
  final VoidCallback onDecline;
  final VoidCallback onExpired;

  /// "2.4 km away" to the store, when known.
  final String? away;
  final bool busy;

  @override
  State<OfferCard> createState() => _OfferCardState();
}

class _OfferCardState extends State<OfferCard> {
  Timer? _tick;
  bool _told = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      _check();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Duration? get _left {
    final at = widget.job.offerExpiresAt;
    if (at == null) return null;
    final d = at.difference(widget.now());
    return d.isNegative ? Duration.zero : d;
  }

  void _check() {
    final left = _left;
    if (left == null || left > Duration.zero || _told || !mounted) return;
    _told = true;
    _tick?.cancel();
    widget.onExpired();
  }

  @override
  Widget build(BuildContext context) {
    final j = widget.job;
    final left = _left;
    final urgent = left != null && left.inSeconds <= 15;
    final drop = [j.drop.area, j.drop.pincode].where((s) => s.isNotEmpty).join(' · ');
    // The customer's active-order card: navy, with a glow at the top right.
    return Layered(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
      base: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(begin: Alignment(-0.4, -1), end: Alignment(0.4, 1), colors: [kNavyMid, kNavy]),
        boxShadow: [sh(0, 14, 30, kInk25)],
      ),
      overlay: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const RadialGradient(center: Alignment(0.8, -1), radius: 0.9, colors: [kGlow60, kGlow00]),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.notifications_active_rounded, color: Colors.white, size: 22),
          const SizedBox(width: 8),
          const Expanded(child: T('New delivery', size: 20, w: 800, ls: -0.02, color: Colors.white)),
          if (left != null)
            Semantics(
              label: tr('Time left to accept'),
              child: RiderTag(countdownText(left), bg: urgent ? kRed : kWhite16, fg: Colors.white, size: 15, h: 32, w: 800),
            ),
        ]),
        const SizedBox(height: 16),
        _OfferLeg(
          icon: Icons.storefront_rounded,
          title: j.storeName.isEmpty ? 'Pharmacy' : j.storeName,
          sub: [j.store.area, if (widget.away != null) widget.away!].where((s) => s.isNotEmpty).join(' · '),
        ),
        const SizedBox(height: 12),
        _OfferLeg(icon: Icons.home_rounded, title: drop.isEmpty ? 'Customer' : drop, sub: j.drop.city),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (j.collectsCash)
            RiderTag('Collect ${rupees(j.amountToCollect)}', bg: kAmberTint, fg: kAmber, size: 14, h: 30)
          else
            const RiderTag('Paid online', bg: kGreenTint, fg: kGreen, size: 14, h: 30),
          RiderTag(itemsText(j.itemCount), bg: kWhite16, fg: Colors.white, size: 14, h: 30),
        ]),
        const SizedBox(height: 18),
        PrimaryButton(
          'Accept',
          height: 64,
          color: kLive,
          loading: widget.busy,
          enabled: !widget.busy,
          onTap: widget.onAccept,
          icon: const Icon(Icons.check_circle_rounded, color: Colors.white),
        ),
        const SizedBox(height: 2),
        Center(child: RiderLink('Decline', size: 16, color: kOnDark, onTap: widget.busy ? null : widget.onDecline)),
      ]),
    );
  }
}

class _OfferLeg extends StatelessWidget {
  const _OfferLeg({required this.icon, required this.title, required this.sub});
  final IconData icon;
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: kWhite12, borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, size: 20, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(title, size: 16, w: 800, color: Colors.white, ellipsis: true),
            if (sub.isNotEmpty) T(sub, size: 13, color: kOnDark, maxLines: 2),
          ]),
        ),
      ]);
}

/// "1:05" left.
String countdownText(Duration d) {
  final s = d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Why the rider turns an offer down, as the server names it.
const declineReasons = ['too_far', 'busy', 'other'];

String declineReasonLabel(String r) => switch (r) {
      'too_far' => 'Too far',
      'busy' => 'I’m busy',
      _ => 'Something else',
    };

/// Asks why the offer is declined. Returns (reason, note), or null if closed.
Future<(String, String?)?> askDeclineReason(BuildContext context) => showAppSheet<(String, String?)>(
      context,
      title: 'Decline this delivery?',
      subtitle: 'Tell us why, so we offer you better ones',
      builder: (c, sc) => _DeclineForm(controller: sc),
    );

class _DeclineForm extends StatefulWidget {
  const _DeclineForm({required this.controller});
  final ScrollController controller;

  @override
  State<_DeclineForm> createState() => _DeclineFormState();
}

class _DeclineFormState extends State<_DeclineForm> {
  String? _reason;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom > 0 ? MediaQuery.viewInsetsOf(context).bottom : MediaQuery.paddingOf(context).bottom;
    return RiderTextScale(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Flexible(
        child: SheetList(controller: widget.controller, padding: const EdgeInsets.fromLTRB(20, 4, 20, 12), children: [
          for (final r in declineReasons)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Semantics(
                selected: _reason == r,
                child: Tap(
                  onTap: () => setState(() => _reason = r),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 60),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _reason == r ? kSapphire : kBorder, width: 1.5),
                      boxShadow: cardShadow,
                    ),
                    child: Row(children: [
                      NRadio(value: _reason == r, size: 24),
                      const SizedBox(width: 12),
                      Expanded(child: T(declineReasonLabel(r), size: 17, w: 700)),
                    ]),
                  ),
                ),
              ),
            ),
          if (_reason == 'other') ...[
            const SizedBox(height: 4),
            NField(label: 'What happened? (optional)', controller: _note, maxLines: 2),
          ],
        ]),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 16 + bottom),
        child: PrimaryButton(
          'Decline delivery',
          height: 60,
          color: kRed,
          enabled: _reason != null,
          onTap: () => Navigator.of(context).pop((_reason!, _reason == 'other' ? _note.text.trim() : null)),
        ),
      ),
    ]));
  }
}
