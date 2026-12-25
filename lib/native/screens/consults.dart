import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/providers.dart';
import '../data/consults.dart';
import '../data/doctors.dart';
import '../kit/kit.dart';
import '../nav.dart';
import 'doctors.dart';
import 'help_live.dart' show shortDay;

/// "Thu 5 Dec, 10:00 AM".
String consultWhen(DateTime? d) {
  if (d == null) return '';
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return '${tr(days[d.weekday - 1])} ${shortDay(d)}, ${fmtTime(TimeOfDay.fromDateTime(d))}';
}

(String, Color, Color) consultStatus(Consult c) => switch (c.status) {
      'pending_payment' => ('Waiting for payment', kAmberTint, kAmber),
      'booked' => ('Booked', kBlueTint, kSapphire),
      'in_progress' => ('Happening now', kGreenTint, kGreen),
      'completed' => ('Completed', kGreenTint, kGreen),
      'no_show' => ('Missed', kRedTint, kRed),
      _ => ('Cancelled', kBg, kSub),
    };

/// Your doctor consults: what's coming up and what's done.
class ConsultsScreen extends ConsumerWidget {
  const ConsultsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(consultsProvider);
    List<Widget> section(String title, List<Consult> list) => [
          box(Label(title, padding: const EdgeInsets.fromLTRB(4, 0, 0, 8)), t: 18),
          box(NGroup(inset: 76, [for (final c in list) _row(context, ref, c)])),
        ];
    return NScreen(
      headerHeight: 80,
      header: const TopBar(title: 'My consults', titleSize: 19),
      onRefresh: () async {
        ref.invalidate(consultsProvider);
        await ref.read(consultsProvider.future).catchError((_) => const <Consult>[]);
      },
      slivers: asyncSlivers<List<Consult>>(
        all,
        onRetry: () => ref.invalidate(consultsProvider),
        top: 4,
        data: (list) {
          if (list.isEmpty) {
            return [
              box(
                Card2(
                  padding: const EdgeInsets.all(20),
                  child: Column(children: [
                    const IconTile('k563048', size: 52),
                    const SizedBox(height: 12),
                    const T('No consults yet', size: 17, w: 800),
                    const SizedBox(height: 4),
                    const T('Book a doctor and your visits show here, with notes and prescriptions.',
                        size: 14, lh: 1.45, color: kSub, align: TextAlign.center),
                    const SizedBox(height: 14),
                    PrimaryButton('Find a doctor', height: 48, onTap: () => go(context, 'DocList')),
                  ]),
                ),
                t: 4,
              ),
            ];
          }
          final up = list.where((c) => c.upcoming).toList()..sort((a, b) => (a.startAt ?? DateTime(0)).compareTo(b.startAt ?? DateTime(0)));
          final past = list.where((c) => !c.upcoming).toList();
          return [
            if (up.isNotEmpty) ...section('UPCOMING', up),
            if (past.isNotEmpty) ...section('PAST', past),
            box(const SizedBox(height: 20)),
          ];
        },
      ),
    );
  }

  Widget _row(BuildContext context, WidgetRef ref, Consult c) {
    final (label, bg, fg) = consultStatus(c);
    return NRow(
      leading: docAvatar(c.initials, size: 48, radius: 15, font: 14, online: false),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      title: c.doctorName,
      sub: [if (c.patientName.isNotEmpty) '${tr('For')} ${c.patientName.split(' ').first}', consultWhen(c.startAt)].join(' · '),
      trailing: Pill(label, bg: bg, fg: fg, size: 11, w: 800, padX: 8),
      onTap: () => showConsult(context, ref, c),
    );
  }
}

/// A consult's details, with what you can do now: join, cancel, or read the notes.
Future<void> showConsult(BuildContext context, WidgetRef ref, Consult c) => showNSheet<void>(
      context,
      (sheet) => _ConsultSheet(c: c, outer: context),
    );

class _ConsultSheet extends ConsumerStatefulWidget {
  const _ConsultSheet({required this.c, required this.outer});
  final Consult c;
  final BuildContext outer;

  @override
  ConsumerState<_ConsultSheet> createState() => _ConsultSheetState();
}

class _ConsultSheetState extends ConsumerState<_ConsultSheet> {
  bool _busy = false;

  Future<void> _cancel() async {
    final ok = await confirm(context, 'Cancel this consult?', 'If you’ve paid, the fee goes back to where it came from.',
        ok: 'Cancel consult', destructive: true);
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(apiClientProvider).send('POST', '/consultations/${widget.c.id}/cancel', body: const {'reason': 'Cancelled by the patient'});
      ref.invalidate(consultsProvider);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      Navigator.of(context).pop();
      toast(widget.outer, 'Consult cancelled');
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toast(context, friendlyError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final (label, bg, fg) = consultStatus(c);
    final summary = c.summaryAvailable ? ref.watch(consultSummaryProvider(c.id)) : null;
    Widget fact(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 96, child: T(k, size: 13, color: kSub)),
            Expanded(child: T(v, size: 14, w: 700)),
          ]),
        );
    return Padding(
      padding: sheetPad(context, top: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          docAvatar(c.initials, size: 52, radius: 17, font: 15, online: false),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(c.doctorName, size: 18, w: 800, ellipsis: true),
              if (c.specialty.isNotEmpty) T(c.specialty, size: 13, color: kSub),
            ]),
          ),
          Pill(label, bg: bg, fg: fg, size: 11, w: 800, padX: 8),
        ]),
        const SizedBox(height: 12),
        fact('When', consultWhen(c.startAt)),
        if (c.patientName.isNotEmpty) fact('For', c.patientName),
        fact('Type', c.mode == 'audio' ? 'Audio call' : 'Video call'),
        fact('Fee', c.fee),
        if (c.reason.isNotEmpty) fact('Reason', c.reason),
        if (c.status == 'pending_payment' && c.holdExpiresAt != null)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: kAmberTint, borderRadius: BorderRadius.circular(14)),
            child: T('${tr('Pay by')} ${fmtTime(TimeOfDay.fromDateTime(c.holdExpiresAt!))} ${tr('to keep this time.')}',
                size: 13, w: 700, color: kAmber),
          ),
        if (c.status == 'booked' && !c.canJoin && c.joinOpensAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: T('${tr('You can join from')} ${consultWhen(c.joinOpensAt)}.', size: 13, lh: 1.45, color: kSub),
          ),
        if (summary != null) ...[
          const SizedBox(height: 14),
          const Label('DOCTOR’S NOTES'),
          const SizedBox(height: 8),
          if (summary.hasValue) _summary(summary.requireValue) else if (summary.hasError) T(friendlyError(summary.error), size: 13, color: kSub) else const SkeletonCard(lines: 2),
        ],
        const SizedBox(height: 18),
        if (c.canJoin)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PrimaryButton('Join the call', onTap: () {
              Navigator.of(context).pop();
              if (c.doctorId != null) selectedDoctorId = c.doctorId!;
              go(widget.outer, 'DocCall');
            }),
          ),
        if (c.status == 'completed' && c.doctorId != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SecondaryButton('Book a follow-up', onTap: () {
              Navigator.of(context).pop();
              selectedDoctorId = c.doctorId!;
              go(widget.outer, 'DocProfile');
            }),
          ),
        if (c.canCancel)
          Center(child: LinkButton(_busy ? 'Cancelling…' : 'Cancel consult', size: 14, color: kRed, onTap: _busy ? null : _cancel)),
        const SizedBox(height: 8),
      ]),
    );
  }

  Widget _summary(Map<String, dynamic> s) => consultNotesCard(s);

}

/// The doctor's notes on a consult: diagnosis, advice, prescription, follow-up.
Widget consultNotesCard(Map<String, dynamic> s) {
  final advice = [for (final a in (s['advice'] as List? ?? const [])) '$a'];
  final rx = s['ePrescription'] is Map ? Map<String, dynamic>.from(s['ePrescription'] as Map) : null;
  final items = [for (final i in (rx?['items'] as List? ?? const [])) if (i is Map) Map<String, dynamic>.from(i)];
  return Card2(
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if ('${s['diagnosis'] ?? ''}'.isNotEmpty) T('${s['diagnosis']}', size: 15, w: 800, lh: 1.35),
      for (final a in advice) Padding(padding: const EdgeInsets.only(top: 6), child: T('•  $a', size: 14, lh: 1.45, color: kBody)),
      if (items.isNotEmpty) ...[
        const SizedBox(height: 12),
        const T('Prescription', size: 14, w: 800),
        for (final i in items)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: T(
                [i['medicineName'], i['dose'], i['frequency'], if (i['durationDays'] != null) '${i['durationDays']} ${tr('days')}']
                    .where((e) => e != null && '$e'.isNotEmpty)
                    .join(' · '),
                size: 13,
                lh: 1.45,
                color: kBody),
          ),
      ],
      if (DateTime.tryParse('${s['followUpDate']}') case final f?)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: T('${tr('Follow up on')} ${shortDay(f)}', size: 13, w: 700, color: kSapphire),
        ),
    ]),
  );
}
