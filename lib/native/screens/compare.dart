import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/data/api_exception.dart';
import '../../core/providers.dart';
import '../data/family.dart';
import '../data/history.dart';
import '../data/lab_results.dart';
import '../data/records.dart';
import '../data/session.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../kit/trend_sheet.dart';

/// Two reports side by side: each result then and now, and whether it got
/// better.
class CompareReportsScreen extends ConsumerStatefulWidget {
  const CompareReportsScreen({super.key});

  @override
  ConsumerState<CompareReportsScreen> createState() => _CompareReportsScreenState();
}

class _CompareReportsScreenState extends ConsumerState<CompareReportsScreen> {
  late int _id = analysisMemberId;
  DateTime? _from;
  DateTime? _to;

  /// Live: the two lab reports picked (record ids), older and newer.
  String? _a;
  String? _b;

  static final _day = DateFormat('d MMM yyyy');

  Future<void> _pick(List<DateTime> dates, bool from) async {
    final labels = [for (final d in dates.reversed) _day.format(d)];
    final cur = from ? _from : _to;
    final v = await pickOne(context, from ? 'Compare from' : 'Compare to', labels, current: cur == null ? null : _day.format(cur));
    if (v == null || !mounted) return;
    final d = dates.firstWhere((x) => _day.format(x) == v);
    setState(() => from ? _from = d : _to = d);
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(sampleModeProvider)) return _live(context);
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    final async = ref.watch(historyProvider(_id));
    final all = async.valueOrNull ?? const <ResultHistory>[];
    final dates = {for (final h in all) for (final p in h.points) DateTime(p.$1.year, p.$1.month, p.$1.day)}.toList()..sort();
    final to = _to ?? (dates.isEmpty ? null : dates.last);
    final from = _from ?? (dates.length < 2 ? null : dates[dates.length - 2]);
    double? at(ResultHistory h, DateTime? d) =>
        d == null ? null : h.points.where((p) => DateUtils.isSameDay(p.$1, d)).map((p) => p.$2).firstOrNull;
    final rows = [
      for (final h in all)
        if (at(h, from) != null && at(h, to) != null) (h, at(h, from)!, at(h, to)!),
    ];
    final better = rows.where((r) => r.$1.change(r.$2, r.$3) > 0).length;
    final worse = rows.where((r) => r.$1.change(r.$2, r.$3) < 0).length;
    final who = family.where((m) => m.id == _id).firstOrNull;

    Widget dateBox(String label, DateTime? d, VoidCallback onTap) => Expanded(
          child: Tap(
            scale: 0.97,
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: softShadow),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T(label, size: 11, w: 800, ls: 0.1, color: kSub),
                    T(d == null ? '—' : _day.format(d), size: 15, w: 800),
                  ]),
                ),
                const Icon(CupertinoIcons.chevron_down, size: 14, color: kSub),
              ]),
            ),
          ),
        );

    return NScreen(
      headerHeight: 90,
      header: TopBar(title: 'Compare reports', titleSize: 20, sub: who == null ? 'What changed between two tests' : 'For ${who.short}'),
      slivers: [
        if (family.length > 1)
          box(
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(children: [
                for (final m in family) ...[
                  Choice(m.short, selected: m.id == _id, onTap: () => setState(() {
                        _id = m.id;
                        _from = null;
                        _to = null;
                      })),
                  const SizedBox(width: 8),
                ],
              ]),
            ),
            t: 4,
          ),
        if (async.isLoading && all.isEmpty)
          box(const Padding(padding: EdgeInsets.all(60), child: Center(child: CupertinoActivityIndicator())))
        else if (dates.length < 2)
          box(const SwaraEmpty('Only one report so far',
              body: 'Once there’s a second report with the same tests, you’ll see what changed here.', frames: SwaraEmpty.relaxed))
        else ...[
          box(
            Row(children: [
              dateBox('FROM', from, () => _pick(dates, true)),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Icon(CupertinoIcons.arrow_right, size: 16, color: kSub)),
              dateBox('TO', to, () => _pick(dates, false)),
            ]),
            t: 14,
          ),
          box(
            Row(children: [
              _count('$better', 'improved', kGreen, kGreenTint),
              const SizedBox(width: 8),
              _count('$worse', worse == 1 ? 'got worse' : 'got worse', kAmber, kAmberTint),
              const SizedBox(width: 8),
              _count('${rows.length - better - worse}', 'steady', kSub, Colors.white),
            ]),
            t: 14,
          ),
          if (rows.isEmpty)
            box(const SwaraEmpty('No tests in common', body: 'These two reports don’t share any tests. Try other dates.'))
          else
            box(
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
                child: Column(children: [
                  for (final (i, r) in rows.indexed) ...[
                    if (i > 0) const Divider(height: 1, thickness: 1, indent: 16, color: kLine),
                    _row(r.$1, r.$2, r.$3, who?.short),
                  ],
                ]),
              ),
              t: 14,
            ),
          box(const T('Tap a result to see every reading.', size: 13, color: kSub, align: TextAlign.center), t: 14, b: 24),
        ],
      ],
    );
  }

  String _reportLabel(HealthRecord r) => '${_day.format(r.date)} · ${r.title}';

  Future<void> _pickReport(List<HealthRecord> reports, bool older) async {
    final labels = [for (final r in reports) _reportLabel(r)];
    final cur = reports.where((r) => r.id == (older ? _a : _b)).firstOrNull;
    final v = await pickOne(context, older ? 'Compare from' : 'Compare to', labels, current: cur == null ? null : _reportLabel(cur));
    if (v == null || !mounted) return;
    final r = reports[labels.indexOf(v)];
    setState(() => older ? _a = r.id : _b = r.id);
  }

  /// Live: two of this member's lab reports, compared by the server.
  Widget _live(BuildContext context) {
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    final who = family.where((m) => m.id == _id).firstOrNull;
    final recs = ref.watch(recordsProvider);
    final reports = [
      for (final r in recs.valueOrNull ?? const <HealthRecord>[])
        if (r.memberId == _id && r.kind == RecordKind.report && (r.hasResults || r.analysisStatus == 'done')) r,
    ]..sort((x, y) => y.date.compareTo(x.date));
    final b = reports.where((r) => r.id == _b).firstOrNull ?? reports.firstOrNull;
    final a = reports.where((r) => r.id == _a).firstOrNull ?? (reports.length > 1 ? reports[1] : null);
    final pair = a != null && b != null && a.id != b.id ? (a.id, b.id) : null;
    final cmp = pair == null ? null : ref.watch(compareProvider(pair));

    Widget reportBox(String label, HealthRecord? r, VoidCallback onTap) => Expanded(
          child: Tap(
            scale: 0.97,
            onTap: onTap,
            label: r == null ? label : '$label ${_reportLabel(r)}',
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: softShadow),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T(label, size: 11, w: 800, ls: 0.1, color: kSub),
                    T(r == null ? '—' : _day.format(r.date), size: 15, w: 800),
                    if (r != null) T(r.title, size: 12, color: kSub, maxLines: 1, ellipsis: true),
                  ]),
                ),
                const Icon(CupertinoIcons.chevron_down, size: 14, color: kSub),
              ]),
            ),
          ),
        );

    final rows = cmp?.valueOrNull?.rows ?? const <CompareRow>[];
    final better = rows.where((r) => r.better == true).length;
    final worse = rows.where((r) => r.better == false).length;

    return NScreen(
      headerHeight: 90,
      header: TopBar(title: 'Compare reports', titleSize: 20, sub: who == null ? 'What changed between two tests' : 'For ${who.short}'),
      slivers: [
        if (family.length > 1)
          box(
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(children: [
                for (final m in family) ...[
                  Choice(m.short, selected: m.id == _id, onTap: () => setState(() {
                        _id = m.id;
                        _a = null;
                        _b = null;
                      })),
                  const SizedBox(width: 8),
                ],
              ]),
            ),
            t: 4,
          ),
        if (recs.isLoading && !recs.hasValue)
          box(const Padding(padding: EdgeInsets.all(60), child: Center(child: CupertinoActivityIndicator())))
        else if (recs.hasError && !recs.hasValue)
          box(VStack(gap: 12, [
            const SwaraEmpty('Couldn’t load the reports', body: 'Check your connection and try again.'),
            SecondaryButton('Try again', onTap: () => ref.invalidate(recordsProvider)),
          ]))
        else if (reports.length < 2)
          box(const SwaraEmpty('Only one report so far',
              body: 'Once there’s a second report with the same tests, you’ll see what changed here.', frames: SwaraEmpty.relaxed))
        else ...[
          box(
            Row(children: [
              reportBox('FROM', a, () => _pickReport(reports, true)),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Icon(CupertinoIcons.arrow_right, size: 16, color: kSub)),
              reportBox('TO', b, () => _pickReport(reports, false)),
            ]),
            t: 14,
          ),
          if (pair == null || cmp == null)
            box(const SwaraEmpty('Pick two different reports', body: 'Choose an earlier report and a later one.'), t: 8)
          else if (cmp.isLoading && !cmp.hasValue)
            box(const Padding(padding: EdgeInsets.all(40), child: Center(child: CupertinoActivityIndicator())))
          else if (cmp.hasError && !cmp.hasValue)
            box(_compareError(cmp.error, pair, who))
          else if (rows.isEmpty)
            box(const SwaraEmpty('No tests in common', body: 'These two reports don’t share any tests. Try other reports.'))
          else ...[
            box(
              Row(children: [
                _count('$better', 'improved', kGreen, kGreenTint),
                const SizedBox(width: 8),
                _count('$worse', 'got worse', kAmber, kAmberTint),
                const SizedBox(width: 8),
                _count('${rows.length - better - worse}', 'steady', kSub, Colors.white),
              ]),
              t: 14,
            ),
            box(
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
                child: Column(children: [
                  for (final (i, r) in rows.indexed) ...[
                    if (i > 0) const Divider(height: 1, thickness: 1, indent: 16, color: kLine),
                    _liveRow(r),
                  ],
                ]),
              ),
              t: 14,
              b: 24,
            ),
          ],
        ],
      ],
    );
  }

  /// Why two reports couldn't be compared, said plainly, with what to do.
  Widget _compareError(Object? e, (String, String) pair, Member? who) {
    final code = e is ApiException ? e.code : '';
    if (code == 'member_consent_required') {
      return VStack(gap: 12, [
        const SwaraEmpty('Their health details need their permission',
            body: 'Reports are read and kept only with their permission. You can turn this off any time in their profile.'),
        PrimaryButton('I have their permission', onTap: () async {
          try {
            await withHealthPermission(
                context, ref, _id, who?.name ?? '', () => ref.read(apiClientProvider).getMap('/records/compare', query: {'a': pair.$1, 'b': pair.$2}));
          } catch (_) {
            return;
          }
          ref.invalidate(compareProvider(pair));
        }),
      ]);
    }
    final (title, body) = switch (code) {
      'same_record' => ('Pick two different reports', 'Choose an earlier report and a later one.'),
      'different_members' => ('These reports are for different people', 'Compare two reports of the same person.'),
      'not_found' => ('One of these reports isn’t there any more', 'Pick another report.'),
      'validation_failed' => ('Couldn’t compare these reports', 'Pick two lab reports and try again.'),
      _ => ('Couldn’t compare these reports', 'Check your connection and try again.'),
    };
    return VStack(gap: 12, [
      SwaraEmpty(title, body: body),
      if (code.isEmpty || code == 'network' || code == 'validation_failed')
        SecondaryButton('Try again', onTap: () => ref.invalidate(compareProvider(pair))),
    ]);
  }

  /// One test in both reports: then, now, the change, and an arrow only
  /// when the server says whether it's better or worse.
  Widget _liveRow(CompareRow r) {
    final unit = r.unit.isEmpty ? '' : ' ${r.unit}';
    final word = r.better == null ? null : (r.better! ? 'Better' : 'Worse');
    final up = double.tryParse('${r.bValue}') != null && double.tryParse('${r.aValue}') != null
        ? double.parse(r.bValue!) > double.parse(r.aValue!)
        : (r.change?.startsWith('+') ?? false);
    final down = double.tryParse('${r.bValue}') != null && double.tryParse('${r.aValue}') != null
        ? double.parse(r.bValue!) < double.parse(r.aValue!)
        : (r.change?.startsWith('-') ?? false);
    final color = r.better == null ? kMuted : (r.better! ? kGreen : kAmber);
    final icon = up ? CupertinoIcons.arrow_up_circle_fill : (down ? CupertinoIcons.arrow_down_circle_fill : CupertinoIcons.minus_circle_fill);
    final offB = const {'high', 'low', 'abnormal', 'critical'}.contains(r.flagB);
    return Semantics(
      label: '${r.name}: ${r.aValue ?? '—'} to ${r.bValue ?? '—'}$unit${word == null ? '' : ', $word'}', // i18n: keep (read aloud)
      container: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(r.name, size: 15, w: 800, ellipsis: true),
              if (r.change != null) T(r.unit.isEmpty ? 'Change: ${r.change}' : 'Change: ${r.change} ${r.unit}', size: 12, color: kSub),
            ]),
          ),
          Flexible(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: T(r.aValue ?? '—', size: 14, w: 600, color: kSub, maxLines: 1, ellipsis: true)),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Icon(CupertinoIcons.arrow_right, size: 12, color: kMuted)),
              Flexible(child: T(r.bValue ?? '—', size: 15, w: 800, color: offB ? kAmber : kInk, maxLines: 1, ellipsis: true)),
            ]),
          ),
          if (word != null) ...[
            const SizedBox(width: 10),
            Icon(icon, size: 20, color: color, semanticLabel: word),
          ],
        ]),
      ),
    );
  }

  Widget _count(String n, String label, Color fg, Color bg) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14), border: bg == Colors.white ? Border.all(color: kLine) : null),
          child: Column(children: [T(n, size: 20, w: 800, color: fg), T(label, size: 12, w: 600, color: fg)]),
        ),
      );

  Widget _row(ResultHistory h, double a, double b, String? who) {
    final c = h.change(a, b);
    // The arrow shows which way the number moved; the colour whether that's good.
    final color = c > 0 ? kGreen : (c < 0 ? kAmber : kMuted);
    final word = c > 0 ? 'Better' : (c < 0 ? 'Worse' : 'Steady');
    final icon = b > a ? CupertinoIcons.arrow_up_circle_fill : (b < a ? CupertinoIcons.arrow_down_circle_fill : CupertinoIcons.minus_circle_fill);
    return Tap(
      scale: 0.99,
      label: '${h.name}: ${fmtNum(a)} to ${fmtNum(b)} ${h.unit}, $word',
      onTap: () => showTrendSheet(context, h, who: who),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(h.name, size: 15, w: 800, ellipsis: true),
              if (h.range.isNotEmpty) T('${h.range} ${h.unit}', size: 12, color: kSub),
            ]),
          ),
          T(fmtNum(a), size: 14, w: 600, color: kSub),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Icon(CupertinoIcons.arrow_right, size: 12, color: kMuted)),
          T(fmtNum(b), size: 15, w: 800, color: h.inRange(b) ? kInk : kAmber),
          const SizedBox(width: 10),
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 4),
          const Icon(CupertinoIcons.chevron_right, size: 13, color: kMuted),
        ]),
      ),
    );
  }
}
