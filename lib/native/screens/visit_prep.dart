import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/doses.dart';
import '../data/family.dart';
import '../data/history.dart';
import '../data/session.dart';
import '../kit/fields.dart';
import '../kit/kit.dart';
import '../kit/trend_sheet.dart';
import '../share/pdf_kit.dart';
import '../share/share_files.dart';

/// One page to take to the doctor: what changed in the results, the
/// medicines, allergies, symptoms in the person's own words and the
/// questions to ask.
class VisitPrepScreen extends ConsumerStatefulWidget {
  const VisitPrepScreen({super.key});

  @override
  ConsumerState<VisitPrepScreen> createState() => _VisitPrepScreenState();
}

class _VisitPrepScreenState extends ConsumerState<VisitPrepScreen> {
  late int _id = analysisMemberId;
  final _symptoms = TextEditingController();
  final _ask = TextEditingController();
  final _mine = <String>[];
  final _skip = <String>{};
  bool _sharing = false;

  @override
  void dispose() {
    _symptoms.dispose();
    _ask.dispose();
    super.dispose();
  }

  List<String> _suggested(List<ResultHistory> hist, List<String> meds) => [
        for (final h in hist.where((h) => !h.inRange(h.latest)).take(3))
          'My ${h.name} is ${fmtNum(h.latest)} ${h.unit}. What should we do about it?',
        if (meds.isNotEmpty) 'Should any of my medicines change?',
        'When should I repeat these tests?',
      ];

  Future<void> _share(BuildContext c, Member m, List<ResultHistory> hist, List<String> meds, List<String> qs) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final b = await PdfBrand.load();
      final doc = pw.Document(theme: b.theme, title: 'Doctor visit – ${m.name}', author: 'SarvaMed');
      final flagged = hist.where((h) => !h.inRange(h.latest)).toList();
      final rest = hist.where((h) => h.inRange(h.latest)).toList();
      String change(ResultHistory h) {
        if (h.points.length < 2) return '';
        final prev = h.points[h.points.length - 2];
        return 'was ${fmtNum(prev.$2)} in ${DateFormat('MMM yyyy').format(prev.$1)}';
      }

      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 32),
        header: (_) => brandHeader(b, 'Doctor visit', right: today()),
        footer: (ctx) => brandFooter(ctx, 'Prepared by the family in SarvaMed to make the visit easier. Not a diagnosis.'),
        build: (_) => [
          pw.Text(m.name, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfInk.ink)),
          pw.Text([if (m.age != null) '${m.age} years', if (m.gender.isNotEmpty) m.gender[0].toUpperCase() + m.gender.substring(1), if (m.bloodGroup != 'unknown') 'Blood ${m.bloodGroup}'].join(' · '),
              style: const pw.TextStyle(fontSize: 10, color: PdfInk.sub)),
          pw.SizedBox(height: 10),
          facts([
            ('Allergies', m.allergies.isEmpty ? 'None known' : m.allergies.join(', ')),
            ('Conditions', m.conditions.isEmpty ? '—' : m.conditions.join(', ')),
          ]),
          if (_symptoms.text.trim().isNotEmpty) ...[h2('Since the last visit'), para(_symptoms.text.trim(), color: PdfInk.ink, size: 11)],
          if (flagged.isNotEmpty) ...[
            h2('Results to discuss'),
            bullets([for (final h in flagged) '${h.name}: ${fmtNum(h.latest)} ${h.unit} (${h.range.toLowerCase()})${change(h).isEmpty ? '' : ', ${change(h)}'}']),
          ],
          if (rest.isNotEmpty) ...[
            h2('In range'),
            para([for (final h in rest) '${h.name} ${fmtNum(h.latest)} ${h.unit}'].join(' · ')),
          ],
          if (meds.isNotEmpty) ...[h2('Current medicines'), bullets(meds)],
          if (qs.isNotEmpty) ...[h2('Questions'), bullets(qs, numbered: true)],
          pw.SizedBox(height: 16),
          h2('Doctor’s notes'),
          for (var i = 0; i < 5; i++)
            pw.Container(height: 22, decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfInk.line)))),
        ],
      ));
      final bytes = await doc.save();
      if (!c.mounted) return;
      await shareWithFiles(
        c,
        text: 'Notes for ${m.short == 'You' ? 'my' : '${m.short}’s'} doctor visit: results, medicines and questions.',
        subject: 'Doctor visit – ${m.name}',
        files: [ShareFile(fileName('${m.name} doctor visit'), bytes)],
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    final m = family.where((x) => x.id == _id).firstOrNull ?? family.firstOrNull;
    final hist = m == null ? const <ResultHistory>[] : (ref.watch(historyProvider(m.id)).valueOrNull ?? const <ResultHistory>[]);
    final doses = ref.watch(dosesProvider).valueOrNull ?? const <Dose>[];
    final meds = <String, Set<String>>{};
    for (final d in doses.where((d) => d.memberId == m?.id)) {
      meds.putIfAbsent(d.name, () => {}).add(slotTitle(d.slot).toLowerCase());
    }
    final medLines = [for (final e in meds.entries) '${e.key} · ${e.value.join(' and ')}'];
    final suggested = _suggested(hist, medLines);
    final qs = [...suggested.where((q) => !_skip.contains(q)), ..._mine];
    final flagged = hist.where((h) => !h.inRange(h.latest)).toList();

    Widget card(String title, List<Widget> children) => Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: softShadow),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Label(title, size: 11, ls: 0.12),
            const SizedBox(height: 8),
            ...children,
          ]),
        );

    return NScreen(
      headerHeight: 90,
      header: TopBar(title: 'Doctor visit prep', titleSize: 20, sub: m == null ? 'One page for the doctor' : 'For ${m.short}'),
      bottom: m == null
          ? null
          : BottomBar(
              child: Builder(
                builder: (c) => PrimaryButton(_sharing ? 'Preparing…' : 'Share as PDF',
                    icon: const Sv('k060268', size: 18, color: Colors.white), onTap: () => _share(c, m, hist, medLines, qs)),
              ),
            ),
      slivers: [
        if (family.length > 1)
          box(
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(children: [
                for (final x in family) ...[
                  Choice(x.short, selected: x.id == m?.id, onTap: () => setState(() {
                        _id = x.id;
                        _skip.clear();
                      })),
                  const SizedBox(width: 8),
                ],
              ]),
            ),
            t: 4,
          ),
        if (m != null)
          box(
            VStack(gap: 14, [
              card('SINCE THE LAST VISIT', [
                CupertinoTextField(
                  controller: _symptoms,
                  scrollPadding: kFieldScrollPadding,
                  minLines: 3,
                  maxLines: 6,
                  placeholder: 'Symptoms, how they’ve been feeling, side effects…',
                  padding: const EdgeInsets.all(12),
                  style: ts(size: 15),
                  decoration: BoxDecoration(color: kField, borderRadius: BorderRadius.circular(14)),
                ),
              ]),
              card('RESULTS TO DISCUSS', [
                if (flagged.isEmpty) const T('All recent results are in range.', size: 14, color: kSub),
                for (final h in flagged)
                  Tap(
                    scale: 0.99,
                    onTap: () => showTrendSheet(context, h, who: m.short),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            T(h.name, size: 15, w: 800),
                            T('${h.range} ${h.unit}', size: 12.5, color: kSub),
                          ]),
                        ),
                        SizedBox(width: 70, height: 30, child: TrendChart(h, labels: false)),
                        const SizedBox(width: 10),
                        T('${fmtNum(h.latest)} ${h.unit}', size: 14.5, w: 800, color: kAmber),
                      ]),
                    ),
                  ),
              ]),
              card('CURRENT MEDICINES', [
                if (medLines.isEmpty) const T('None on the dose list.', size: 14, color: kSub),
                for (final l in medLines) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: T(l, size: 14.5, w: 600)),
                if (m.allergies.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  T('Allergic to ${m.allergies.join(', ')}', size: 13.5, w: 700, color: kRed),
                ],
              ]),
              card('QUESTIONS TO ASK', [
                for (final q in qs)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Padding(padding: EdgeInsets.only(top: 3), child: Icon(CupertinoIcons.question_circle_fill, size: 17, color: kSapphire)),
                      const SizedBox(width: 8),
                      Expanded(child: T(q, size: 14.5, lh: 1.4)),
                      Tap(
                        scale: 0.9,
                        label: 'Remove question',
                        onTap: () => setState(() => _mine.contains(q) ? _mine.remove(q) : _skip.add(q)),
                        child: const Padding(padding: EdgeInsets.all(4), child: Icon(CupertinoIcons.xmark, size: 14, color: kMuted)),
                      ),
                    ]),
                  ),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(
                    child: CupertinoTextField(
                      controller: _ask,
                      scrollPadding: kFieldScrollPadding,
                      placeholder: 'Add your own question',
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                      style: ts(size: 15),
                      decoration: BoxDecoration(color: kField, borderRadius: BorderRadius.circular(12)),
                      onSubmitted: (v) => setState(() {
                        if (v.trim().isNotEmpty) _mine.add(v.trim());
                        _ask.clear();
                      }),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tap(
                    scale: 0.9,
                    label: 'Add question',
                    onTap: () => setState(() {
                      if (_ask.text.trim().isNotEmpty) _mine.add(_ask.text.trim());
                      _ask.clear();
                    }),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(color: kSapphire, borderRadius: BorderRadius.circular(12)),
                      child: const Icon(CupertinoIcons.add, size: 20, color: Colors.white),
                    ),
                  ),
                ]),
              ]),
            ]),
            t: 12,
            b: 24,
          ),
      ],
    );
  }
}
