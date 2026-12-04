import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../data/session.dart';

import '../../core/providers.dart';
import '../../features/anatomy/anatomy_report.dart';
import '../../features/anatomy/anatomy_view.dart';
import '../data/format.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';
import '../data/history.dart';
import '../kit/trend_sheet.dart';
import '../share/report_share.dart';
import '../share/share_files.dart';
import '../share/widget_shot.dart';

const _titles = <String, String>{
  'heart': 'Heart and cholesterol',
  'diabetes': 'Blood sugar',
  'kidney': 'Kidneys',
  'liver': 'Liver',
  'lungs': 'Lungs',
  'thyroid': 'Thyroid',
  'bones': 'Bones and calcium',
  'vitamins': 'Vitamins',
  'blood': 'Blood count',
  'other': 'Other results',
};

class _Data {
  const _Data({
    required this.name,
    required this.initials,
    required this.female,
    required this.title,
    required this.line,
    required this.report,
    required this.systems,
    required this.trends,
    required this.sample,
    this.lab,
    this.date,
    this.about,
    this.recordId,
  });
  final String name;
  final String initials;
  final bool female;
  final String title;
  final String line;
  final List<OrganReport> report;
  final List<Map<String, dynamic>> systems;
  final List<dynamic> trends;
  final bool sample;
  final String? lab;
  final String? date;
  final String? about;
  final int? recordId;

  bool get fits => sample || systems.any((s) => s['system'] == 'diabetes');

  static final papa = _Data(
    name: 'Papa',
    initials: 'RS',
    female: false,
    title: 'HbA1c and lipid profile',
    line: 'Papa · Thyrocare · 14 Nov 2026',
    report: [
      const OrganReport(key: 'heart', label: 'Heart', value: 'LDL 132 mg/dL', tone: 'warn', system: 'heart', findings: [
        Finding('LDL cholesterol', '132', 'mg/dL', null, 100, 'high'),
        Finding('HDL cholesterol', '48', 'mg/dL', 40, null, 'normal'),
        Finding('Triglycerides', '142', 'mg/dL', null, 150, 'normal'),
        Finding('Total cholesterol', '198', 'mg/dL', null, 200, 'normal'),
      ]),
      const OrganReport(
          key: 'pancreas',
          label: 'Pancreas',
          value: 'HbA1c 7.4 %',
          tone: 'warn',
          system: 'diabetes',
          headline: 'Blood sugar has slipped a little',
          findings: [
            Finding('HbA1c', '7.4', '%', null, 7, 'high'),
            Finding('Fasting glucose', '138', 'mg/dL', 70, 100, 'high'),
          ]),
      const OrganReport(
          key: 'kidney_r',
          label: 'Kidneys',
          value: 'eGFR 88',
          tone: 'ok',
          system: 'kidney',
          headline: 'Kidneys look healthy',
          findings: [
            Finding('eGFR', '88', 'mL/min', 60, null, 'normal'),
            Finding('Creatinine', '0.9', 'mg/dL', 0.7, 1.3, 'normal'),
          ]),
      const OrganReport(key: 'liver', label: 'Liver', system: 'liver'),
      const OrganReport(key: 'lung_l', label: 'Lungs', system: 'lungs'),
    ],
    systems: const [],
    trends: const [],
    sample: true,
    lab: 'Thyrocare',
    date: '14 Nov 2026',
    about: '62 yrs · Male',
  );
}

final _analysisProvider = FutureProvider.autoDispose.family<_Data, int>((ref, id) async {
  try {
    final api = ref.read(apiClientProvider);
    final member = await api.getMap('/family-members/$id');
    final ins = await api.getMap('/family-members/$id/insights');
    final recs = await api.getMap('/records', query: {'familyMemberId': '$id'});
    final name = memberName(member);
    final lab = (recs['items'] as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .where((e) => e['type'] == 'lab_report' && e['hasResults'] == true)
        .firstOrNull;
    final date = lab == null ? null : DateFormat('d MMM yyyy').format(DateTime.parse('${lab['recordDate']}'));
    final systems = [for (final s in (ins['bodySystems'] as List? ?? const [])) Map<String, dynamic>.from(s as Map)];
    final d = _Data(
      name: name,
      initials: initials('${member['name']}'),
      female: member['gender'] == 'female',
      title: lab == null ? 'Health insights' : '${lab['title']}',
      line: [name, if (lab?['labName'] != null) '${lab!['labName']}', if (date != null) date].join(' · '),
      report: reportFromInsights(ins),
      systems: systems,
      trends: ins['trends'] as List? ?? const [],
      sample: false,
      lab: lab?['labName'] == null ? null : '${lab!['labName']}',
      date: date,
      about: _about(member),
      recordId: lab?['id'] is int ? lab!['id'] as int : int.tryParse('${lab?['id']}'),
    );
    anatomyFemale.value = d.female;
    anatomyReport.value = d.report;
    return d;
  } catch (_) {
    if (ref.read(sampleModeProvider)) return _Data.papa;
    rethrow;
  }
});

String? _about(Map<String, dynamic> m) {
  final dob = DateTime.tryParse('${m['dateOfBirth'] ?? ''}');
  final g = '${m['gender'] ?? ''}';
  final parts = [
    if (dob != null) '${(DateTime.now().difference(dob).inDays / 365.25).floor()} yrs',
    if (g.isNotEmpty) g[0].toUpperCase() + g.substring(1),
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

List<R> _summaryRuns(_Data d) {
  if (d.sample) {
    return const [
      R('Kidneys and good cholesterol look healthy. '),
      R('Blood sugar has slipped a little', w: 700),
      R(' since August, and '),
      R('LDL is still above goal', w: 700),
      R(' but improving. Nothing urgent. Worth discussing at Papa’s next check-up.'),
    ];
  }
  final runs = <R>[];
  for (final s in d.systems.where((s) => s['status'] == 'good')) {
    runs.add(R('${s['headline']}. '));
  }
  for (final s in d.systems.where((s) => s['status'] != 'good')) {
    runs.add(R('${s['headline']}', w: 700));
    runs.add(const R('. '));
  }
  final critical = d.systems.any((s) => s['status'] == 'critical');
  runs.add(R(critical ? 'Please talk to a doctor soon.' : 'Nothing urgent. Worth discussing at ${d.name}’s next check-up.'));
  return runs;
}

/// Everything the share sheet needs: our summary, the results and next steps.
String _title(String k) => switch (k) {
      'diabetes' => 'Blood sugar',
      'heart' => 'Heart and cholesterol',
      'kidney' => 'Kidneys',
      'vitamins' => 'Vitamins',
      _ => k.isEmpty ? k : k[0].toUpperCase() + k.substring(1),
    };

/// The heart's estimated stress, as the Analysis screen works it out.
(int, int)? _stress(String system, List<Finding> fs) {
  if (system != 'heart' || fs.isEmpty) return null;
  final worst = fs.fold<int>(0, (a, f) => f.flag == 'critical' ? 3 : (f.flag == 'normal' ? (a > 1 ? a : 1) : (a > 2 ? a : 2)));
  return (worst, const [8, 24, 46, 78][worst]);
}

ReportShare _shareFor(_Data d) {
  final fs = d.sample
      ? [for (final r in d.report) ...r.findings]
      : [
          for (final s in d.systems)
            for (final f in (s['findings'] as List? ?? const [])) Finding.fromJson(Map<String, dynamic>.from(f as Map)),
        ];
  final badF = fs.where((f) => f.flag != 'normal').toList();
  String vu(Finding f) => f.unit.isEmpty ? f.value : '${f.value} ${f.unit}';
  final when = DateFormat('d MMMM yyyy').format(clock().add(const Duration(days: 90)));
  return ReportShare(
    person: d.name,
    about: d.about,
    title: d.title,
    lab: d.lab,
    date: d.date,
    recordId: d.recordId,
    summary: _summaryRuns(d).map((r) => r.text).join().trim(),
    sections: d.sample
        ? [
            for (final r in d.report.where((r) => r.findings.isNotEmpty))
              ReportSection(r.label, r.findings.any((f) => f.flag != 'normal') ? 'watch' : 'good', r.headline ?? '', r.findings,
                  stress: _stress(r.system, r.findings), organKey: r.key),
          ]
        : [
            for (final s in d.systems)
              ReportSection(
                _title('${s['system']}'),
                switch ('${s['status']}') { 'good' => 'good', 'critical' => 'act', _ => 'watch' },
                '${s['headline'] ?? ''}',
                [for (final f in (s['findings'] as List? ?? const [])) Finding.fromJson(Map<String, dynamic>.from(f as Map))],
                stress: _stress('${s['system']}', [
                  for (final f in (s['findings'] as List? ?? const [])) Finding.fromJson(Map<String, dynamic>.from(f as Map))
                ]),
                organKey: d.report.where((r) => r.system == '${s['system']}' && !r.systemic).firstOrNull?.key,
              ),
          ],
    next: d.sample
        ? const [
            ('Share this with Dr. Meera Rao', 'Follow-up due in December'),
            ('Retest HbA1c in 3 months', 'Around 14 February 2027'),
            ('Keep taking all 3 medicines', 'Telmisartan, Metformin and Atorvastatin'),
          ]
        : [
            ('Share this with your doctor', 'Bring it to your next visit'),
            badF.isEmpty ? ('Everything looks fine', 'A yearly check-up is enough') : ('Retest ${badF.first.name} in 3 months', 'Around $when'),
          ],
    questions: d.sample
        ? const [
            'Is my HbA1c of 7.4 a reason to change Metformin?',
            'Should the Atorvastatin dose go up, since LDL is still 132?',
            'How often should I check sugar at home?',
          ]
        : [
            for (final f in badF.take(2)) 'Is my ${f.name} of ${vu(f)} something I should act on?',
            if (badF.isNotEmpty) 'What can I change in my daily routine to improve it?',
            'When should I repeat these tests?',
            'Do any of my medicines affect these results?',
          ].take(3).toList(),
  );
}

/// Shares our summary as the message with the lab report and our analysis attached.
Future<void> shareReport(BuildContext c, WidgetRef ref, ReportShare r) async {
  HapticFeedback.selectionClick();
  final bundle = await reportBundle(r, ref.read(apiClientProvider));
  if (!c.mounted) return;
  await shareWithFiles(c, text: bundle.$1, subject: '${r.person} – ${r.title}', files: bundle.$2);
}

/// Shares the latest report of [memberId] with its analysis, from anywhere.
Future<void> shareMemberReport(BuildContext c, int memberId) async {
  final container = ProviderScope.containerOf(c, listen: false);
  final sub = container.listen(_analysisProvider(memberId).future, (_, __) {});
  try {
    final d = await sub.read();
    if (!c.mounted) return;
    final r = _shareFor(d);
    final bundle = await reportBundle(r, container.read(apiClientProvider));
    if (!c.mounted) return;
    await shareWithFiles(c, text: bundle.$1, subject: '${r.person} – ${r.title}', files: bundle.$2);
  } finally {
    sub.close();
  }
}

String? _trendNote(String test, List<dynamic> trends) {
  for (final t in trends) {
    final m = Map<String, dynamic>.from(t as Map);
    if (m['testName'] != test) continue;
    final pts = (m['points'] as List? ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    if (pts.length < 2) return null;
    final a = pts[pts.length - 2]['value'] as num, b = pts.last['value'] as num;
    String n(num v) => v % 1 == 0 ? '${v.toInt()}' : '$v';
    final month = DateFormat('MMMM').format(DateTime.parse('${pts[pts.length - 2]['date']}'));
    if (b < a) return 'Down from ${n(a)} in $month';
    if (b > a) return 'Up from ${n(a)} in $month';
    return 'Same as in $month';
  }
  return null;
}

class AnalysisScreen extends ConsumerStatefulWidget {
  const AnalysisScreen({super.key});

  @override
  ConsumerState<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends ConsumerState<AnalysisScreen> {
  String? _sys;
  bool _sharing = false;

  /// Shares the report with pictures of what this screen shows: the 3D body
  /// with its labels, each body system's card and the result charts.
  (_Data, List<String>, List<Finding>)? _last;

  Future<void> _share(BuildContext c, _Data d, List<String> sysList, List<Finding> findings) async {
    if (_sharing) return;
    HapticFeedback.selectionClick();
    setState(() => _sharing = true);
    try {
      final r = await _capture(d, sysList, findings);
      final bundle = await reportBundle(r, ref.read(apiClientProvider));
      if (!c.mounted) return;
      await shareWithFiles(c, text: bundle.$1, subject: '${r.person} – ${r.title}', files: bundle.$2);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<ReportShare> _capture(_Data d, List<String> sysList, List<Finding> findings) async {
    final anatomy = await AnatomyView.snapshot();
    final shots = <Uint8List>[];
    Future<void> shot(Widget w) async {
      if (!mounted) return;
      final png = await widgetToPng(context, Padding(padding: const EdgeInsets.all(1), child: w));
      if (png != null) shots.add(png);
    }

    // The charts only; results are written out as text in the PDF. A thin
    // outline stands in for the card shadows, which a picture would clip.
    const outline = [BoxShadow(color: kLine, spreadRadius: 1)];
    for (final w in _tail(d, findings, outline, visualsOnly: true)) {
      if (w is! T) await shot(w);
    }
    final base = _shareFor(d);
    final organs = await AnatomyView.organSnapshots(base.sections.map((s) => s.organKey).whereType<String>().toList());
    return base.withVisuals(anatomy: anatomy, visuals: shots, organs: organs);
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(_analysisProvider(analysisMemberId));
    if (a.valueOrNull == null && !ref.watch(sampleModeProvider)) {
      return NScreen(
        headerHeight: 84,
        header: const TopBar(title: 'Health insights', titleSize: 19),
        slivers: [
          box(
            a.hasError
                ? const SwaraEmpty('Couldn’t load the report', body: 'Check your connection and try again.')
                : const SkeletonCard(),
            t: 20,
          ),
        ],
      );
    }
    final d = a.valueOrNull ?? _Data.papa;
    ref.watch(historyProvider(analysisMemberId)); // past readings, for the charts and trend sheets
    final findings = d.sample
        ? [for (final r in d.report) ...r.findings]
        : [
            for (final s in d.systems)
              for (final f in (s['findings'] as List? ?? const [])) Finding.fromJson(Map<String, dynamic>.from(f as Map)),
          ];
    final bad = findings.where((f) => f.flag != 'normal').length;
    final ok = findings.length - bad;
    final sysList = d.sample
        ? d.report.where((r) => r.findings.isNotEmpty).map((r) => r.system).toList()
        : [for (final s in d.systems) '${s['system']}'];
    _last = (d, sysList, findings);
    final firstBad =
        d.sample ? 'heart' : (d.systems.where((s) => s['status'] != 'good').firstOrNull ?? d.systems.firstOrNull)?['system'] as String?;
    final sys = (_sys != null && d.report.any((r) => r.system == _sys)) ? _sys : firstBad;
    final entry = sys == null ? null : d.report.where((r) => r.system == sys).firstOrNull;
    const card = cardShadow;

    return NScreen(
      headerHeight: 0,
      extraBottom: 40,
      background: const DecoratedBox(
        decoration: BoxDecoration(
            gradient: RadialGradient(center: Alignment(0, -0.56), radius: 1.0, colors: [Colors.white, kCloud, kBg], stops: [0, 0.5, 1])),
      ),
      bottom: SheetBar(
        child: Row(children: [
          Expanded(
              flex: 10,
              child: SecondaryButton('Ask a doctor',
                  icon: const Sv('k201a36', size: 17, color: kSapphire), onTap: () => go(context, 'DocProfile'))),
          const SizedBox(width: 10),
          Expanded(
            flex: 15,
            child: PrimaryButton('Save to Records', icon: const Sv('kdfa8cc', size: 18, color: Colors.white), onTap: () {
              HapticFeedback.mediumImpact();
              toast(context, 'Saved to ${d.name}’s records');
            }),
          ),
        ]),
      ),
      slivers: [
        box(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconBtn('k09c17d', label: 'Back', onTap: () => back(context)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Row(children: [
                    Sv('kaa64cf', size: 13, color: kAzure),
                    SizedBox(width: 6),
                    Label('INSIGHTS', size: 11, ls: 0.16, color: kAzure)
                  ]),
                  T(d.title, size: 18, w: 800, maxLines: 1, ellipsis: true),
                ]),
              ),
              Builder(
                  builder: (c) => _sharing
                      ? Container(
                          width: 44,
                          height: 44,
                          decoration:
                              BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: [sh(0, 6, 16, kInk08)]),
                          child: const Center(child: CupertinoActivityIndicator()),
                        )
                      : IconBtn('k74686c', label: 'Share', onTap: () => _share(c, d, sysList, findings))),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Container(
                width: 22,
                height: 22,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: kSky),
                child: Center(child: T(d.initials, size: 7, w: 800, color: kSapphire)),
              ),
              const SizedBox(width: 8),
              Expanded(child: T(d.line, size: 13, color: kSub, maxLines: 1, ellipsis: true)),
            ]),
            const SizedBox(height: 6),
            Center(
              child: Container(
                width: 350,
                height: 470,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const RadialGradient(
                      center: Alignment(0, -0.16), radius: 0.8, colors: [Colors.white, Color(0xFFEDF1F7), kFog], stops: [0, 0.7, 1]),
                ),
                child: AnatomyView.supported
                    ? ValueListenableBuilder<bool>(
                        valueListenable: anatomyFemale,
                        builder: (_, f, __) => AnatomyView(
                          key: ValueKey(f),
                          female: f,
                          showSheet: false,
                          onOrgan: (k) {
                            if (k == null) return;
                            final r = reportFor(anatomyReport.value, k);
                            if (r == null || r.system.isEmpty) return;
                            HapticFeedback.selectionClick();
                            setState(() => _sys = r.system);
                          },
                        ),
                      )
                    : const Center(child: T('Loading 3D anatomy', size: 13, w: 700, color: kSub)),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -6),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _legend(kOrange, bad == 1 ? '1 needs attention' : '$bad need attention'),
                const SizedBox(width: 8),
                _legend(kLive, '$ok normal'),
              ]),
            ),
            const SizedBox(height: 2),
            const T('Tap an organ to fly in · drag to turn the body', size: 12, color: kMuted, align: TextAlign.center),
            if (sysList.length > 1) ...[
              const SizedBox(height: 14),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  children: [
                    for (final s in sysList) ...[
                      Choice(_titles[s] ?? s, h: 36, size: 13, padX: 14, selected: s == sys, onTap: () => setState(() => _sys = s)),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
            ],
          ]),
          t: MediaQuery.paddingOf(context).top > 0 ? 6 : 18,
        ),
        box(
          VStack(gap: 16, [
            if (entry != null)
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(a), child: c)),
                child: KeyedSubtree(key: ValueKey(sys), child: _detail(sys!, entry, d, card)),
              ),
            _short(d),
            ..._tail(d, findings, card),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Sv('k90b2ac', size: 16, color: kSub),
              const SizedBox(width: 10),
              Expanded(
                  child: T(
                      'This analysis explains the report in general terms. It isn’t a diagnosis. Please confirm any change in treatment with ${d.name}’s doctor.',
                      size: 12,
                      lh: 1.5,
                      color: kSub)),
            ]),
          ]),
          t: 18,
          b: 20,
        ),
      ],
    );
  }

  Widget _legend(Color c, String t) => Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), boxShadow: softShadow),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: c)),
          const SizedBox(width: 6),
          T(t, size: 12, w: 700, color: kInk2),
        ]),
      );

  Widget _detail(String sys, OrganReport e, _Data d, List<BoxShadow> card) {
    final heart = sys == 'heart' && d.sample;
    final gauge = sys == 'heart' && e.findings.isNotEmpty;
    final worst = e.findings.fold<int>(0, (a, f) => f.flag == 'critical' ? 3 : (f.flag == 'normal' ? (a > 1 ? a : 1) : (a > 2 ? a : 2)));
    final level = const ['None', 'Mild', 'Moderate', 'High'][worst];
    final score = const [8, 24, 46, 78][worst];
    Widget row(Finding f, bool first) {
      final normal = f.flag == 'normal';
      final note = normal ? null : (d.sample && f.name == 'LDL cholesterol' ? 'Down from 141 in August' : _trendNote(f.name, d.trends));
      return Tap(
        scale: 0.99,
        haptic: false,
        label: '${f.name} ${f.value} ${f.unit}',
        onTap: () => _trend(f.name, d.name),
        child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: kLine))),
        child: Row(children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [T(f.name, size: 14, w: 700), if (note != null) T(note, size: 12, color: kSub)])),
          T(f.unit.isEmpty ? f.value : '${f.value} ${f.unit}', size: 14, w: 700),
          const SizedBox(width: 10),
          Pill(
            normal ? 'Normal' : (f.flag == 'critical' ? 'Critical' : 'Attention'),
            bg: normal ? kGreenTint : (f.flag == 'critical' ? kRedTint : kAmberTint),
            fg: normal ? kGreen : (f.flag == 'critical' ? kRed : kAmber),
            size: 11,
            w: 800,
            h: 22,
            padX: 8,
          ),
        ]),
      ));
    }

    return Card2(
      shadow: card,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        T(_titles[sys] ?? e.label, size: 17, w: 800),
        if (gauge) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: const Color(0xFFFBF7F3),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFF1E3D6))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Expanded(child: T('ESTIMATED STRESS', size: 12, w: 800, ls: 0.06, color: kSub)),
                Container(width: 8, height: 8, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFF5A14))),
                const SizedBox(width: 6),
                T('$level · $score/100', size: 13, w: 800),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                for (final (i, c) in const [kLive, Color(0xFFE0A100), Color(0xFFFF5A14), kRed].indexed) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: motionOff ? 1 : 0, end: 1),
                      duration: Duration(milliseconds: 300 + 150 * i),
                      builder: (_, v, __) => Container(
                          height: 8,
                          decoration: BoxDecoration(
                              color: (i <= worst ? c : kBorder).withValues(alpha: v), borderRadius: BorderRadius.circular(4))),
                    ),
                  ),
                ],
              ]),
              const SizedBox(height: 6),
              const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                T('None', size: 10, w: 700, color: kMuted),
                T('Mild', size: 10, w: 700, color: kMuted),
                T('Moderate', size: 10, w: 700, color: kMuted),
                T('High', size: 10, w: 700, color: kMuted),
              ]),
              const SizedBox(height: 12),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  margin: const EdgeInsets.only(top: 2),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), boxShadow: [sh(0, 2, 6, kInk08)]),
                  child: Center(
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFFF5A14),
                          boxShadow: [sh(0, 0, 0, const Color(0x33FF5A14), spread: 3)]),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Rt([
                      R('Where: ', w: 800),
                      R('the coronary arteries (the heart’s own blood vessels) and the front wall they feed. The glow on the 3D heart marks this area.')
                    ], size: 13, lh: 1.45),
                    SizedBox(height: 4),
                    T('High LDL slowly builds plaque here. This is a risk estimate from blood tests, not a scan. Only an ECG or echo can show actual changes.',
                        size: 12, lh: 1.45, color: kSub),
                  ]),
                ),
              ]),
            ]),
          ),
        ],
        if (e.findings.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (final (i, f) in e.findings.indexed) row(f, i == 0),
        ],
        const SizedBox(height: 12),
        T(
          heart
              ? 'The “bad” cholesterol is still above the goal for someone with diabetes, but it has come down since August. Atorvastatin is working; it may need a small push.'
              : (e.findings.isEmpty ? 'No ${e.label.toLowerCase()} results yet. A test would show here.' : (e.headline ?? '')),
          size: 14,
          lh: 1.55,
        ),
        if (heart) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: kBg, borderRadius: BorderRadius.circular(14)),
            child: VStack(gap: 8, [
              for (final t in const [
                'Continue Atorvastatin at night',
                'Fewer fried snacks and ghee-heavy food',
                'Ask Dr. Rao whether the dose is right'
              ])
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                      margin: const EdgeInsets.only(top: 6),
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: kSapphire)),
                  const SizedBox(width: 8),
                  Expanded(child: T(t, size: 13, lh: 1.45, color: kInk2)),
                ]),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _short(_Data d) {
    final runs = _summaryRuns(d);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kIceSoft, kSky]),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Sv('k0db4c7', size: 15, color: kSapphire),
          SizedBox(width: 8),
          T('IN SHORT', size: 12, w: 800, ls: 0.12, color: kSapphire)
        ]),
        const SizedBox(height: 8),
        Rt(runs, size: 15, lh: 1.6),
      ]),
    );
  }

  Widget _compareRow(List<BoxShadow> card) {
    Widget row(IconData icon, String title, String sub, String to) => Tap(
          scale: 0.98,
          onTap: () => go(context, to),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, size: 19, color: kSapphire),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T(title, size: 15, w: 800),
                  T(sub, size: 13, color: kSub),
                ]),
              ),
              const Icon(CupertinoIcons.chevron_right, size: 15, color: kMuted),
            ]),
          ),
        );
    return Card2(
      shadow: card,
      padding: EdgeInsets.zero,
      child: Column(children: [
        row(CupertinoIcons.arrow_right_arrow_left, 'Compare with an earlier report', 'See what improved and what got worse', 'CompareReports'),
        const Divider(height: 1, thickness: 1, indent: 66, color: kLine),
        row(CupertinoIcons.doc_text, 'Prepare for the doctor visit', 'Results, medicines and questions on one page', 'VisitPrep'),
      ]),
    );
  }

  /// Every past reading of [name], from a tapped result.
  void _trend(String name, String who) {
    final list = ref.read(historyProvider(analysisMemberId)).valueOrNull ?? const <ResultHistory>[];
    final h = list.where((x) => x.name == name).firstOrNull;
    if (h != null) showTrendSheet(context, h, who: who);
  }

  List<Widget> _tail(_Data d, List<Finding> fs, List<BoxShadow> card, {bool visualsOnly = false}) {
    final hist = {for (final h in ref.read(historyProvider(analysisMemberId)).valueOrNull ?? const <ResultHistory>[]) h.name: h};
    ResultHistory? histFor(String name) =>
        hist[name] ?? hist[switch (name) { 'HbA1c, 18 months' => 'HbA1c', 'Kidney filtering (eGFR)' => 'eGFR', _ => name }];
    Widget resultCard(String icon, String name, String value, String unit, bool okFlag, Widget chart) => Tap(
        scale: 0.97,
        label: '$name $value $unit',
        onTap: histFor(name) == null ? null : () => showTrendSheet(context, histFor(name)!, who: d.name),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: card),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconTile(icon, size: 28, iconSize: 15, radius: 9),
              const SizedBox(width: 8),
              Expanded(child: T(name, size: 12, w: 700, lh: 1.2, color: kInk2, maxLines: 2)),
              Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: okFlag ? kLive : kOrange)),
            ]),
            const SizedBox(height: 10),
            SizedBox(height: 64, child: Align(alignment: Alignment.bottomCenter, child: chart)),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              T(value, size: 28, w: 500, ls: -0.03),
              const SizedBox(width: 4),
              T(unit, size: 12, color: kSub),
            ]),
          ]),
        ));
    Widget grid(List<Widget> cards) => Column(children: [
          for (var i = 0; i < cards.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 12),
            IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: cards[i]),
              const SizedBox(width: 12),
              Expanded(child: i + 1 < cards.length ? cards[i + 1] : const SizedBox())
            ])),
          ],
        ]);
    Widget nextRow(String icon, String t, String s, String a, String target, {bool line = true}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: line ? const Border(top: BorderSide(color: kLine)) : null),
          child: Row(children: [
            IconTile(icon),
            const SizedBox(width: 12),
            Expanded(
                child:
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [T(t, size: 15, w: 700), T(s, size: 13, color: kSub)])),
            Tap(
              scale: 0.92,
              onTap: () => a == 'Remind' ? toast(context, 'We’ll remind you') : go(context, target),
              child: Pill(a, size: 13, h: 32, padX: 12),
            ),
          ]),
        );
    Widget questions(List<String> qs) => Card2(
          shadow: card,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Padding(padding: EdgeInsets.only(bottom: 4), child: T('Questions to ask the doctor', size: 16, w: 800)),
            for (final (i, q) in qs.indexed)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(border: i > 0 ? const Border(top: BorderSide(color: kLine)) : null),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                      width: 22,
                      height: 22,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: kBlueTint),
                      child: Center(child: T('${i + 1}', size: 12, w: 800, color: kSapphire))),
                  const SizedBox(width: 10),
                  Expanded(child: T(q, size: 14, lh: 1.45)),
                ]),
              ),
          ]),
        );

    if (d.fits) {
      const bars = [
        Color(0xFFC9D9F0),
        Color(0xFF9EBCE6),
        Color(0xFFC9D9F0),
        Color(0xFF7FA6DD),
        Color(0xFF9EBCE6),
        Color(0xFFC9D9F0),
        Color(0xFF9EBCE6),
        Color(0xFF7FA6DD),
        Color(0xFF9EBCE6),
        Color(0xFF5D8BCF),
        Color(0xFF7FA6DD),
        Color(0xFFE9B98A),
        Color(0xFF7FA6DD),
        Color(0xFF5D8BCF),
        Color(0xFF7FA6DD),
        Color(0xFFE9B98A),
        kOrange,
        kOrange,
      ];
      return [
        const T('All results', size: 17, w: 800, ls: -0.01),
        grid([
          resultCard(
              'k66423d',
              'HbA1c, 18 months',
              '7.4',
              '%',
              false,
              GridView.count(
                  crossAxisCount: 6,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                  childAspectRatio: 1.4,
                  padding: EdgeInsets.zero,
                  children: [
                    for (final c in bars) Container(decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4)))
                  ])),
          resultCard('ka6c720', 'LDL cholesterol', '132', 'mg/dL', false, const Sv('k014d81', h: 64)),
          resultCard('k7656b7', 'Kidney filtering (eGFR)', '88', 'mL/min', true, const Sv('k47a444', h: 64)),
          resultCard('ka26878', 'Fasting glucose', '138', 'mg/dL', false, const Sv('k5c2a2a', h: 64)),
        ]),
        if (!visualsOnly) _compareRow(card),
        Card2(
          shadow: card,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Expanded(child: T('HbA1c over time', size: 16, w: 800)),
              T('Up 0.3 since Aug', size: 12, w: 700, color: kRed),
            ]),
            const SizedBox(height: 4),
            Row(children: [
              const SizedBox(width: 16, child: DashedLine(color: kLive, stroke: 1.5)),
              const SizedBox(width: 6),
              const T('Target: below 7.0', size: 12, color: kSub)
            ]),
            const SizedBox(height: 14),
            SizedBox(
              height: 150,
              child: Stack(children: [
                const Positioned(left: 0, right: 0, bottom: 92, child: DashedLine(color: kLive, stroke: 1.5)),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (final b in const [
                    ('6.8', 55.0, 'Nov 25'),
                    ('7.0', 69.0, 'Feb'),
                    ('6.9', 62.0, 'May'),
                    ('7.1', 76.0, 'Aug'),
                    ('7.4', 96.0, 'Nov')
                  ])
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        T(b.$1, size: 11, w: 800, color: b.$3 == 'Nov' ? kAmber : kInk2),
                        const SizedBox(height: 4),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: motionOff ? b.$2 : 0, end: b.$2),
                          duration: const Duration(milliseconds: 900),
                          curve: Curves.easeOutCubic,
                          builder: (_, h, __) => Container(
                            width: 26,
                            height: h,
                            decoration: BoxDecoration(
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(8), bottom: Radius.circular(4)),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: b.$3 == 'Nov' ? const [Color(0xFFF0A867), kOrange] : const [Color(0xFF7FA6DD), kAzure],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        T(b.$3, size: 11, color: kSub),
                      ]),
                    ),
                ]),
              ]),
            ),
          ]),
        ),
        if (!visualsOnly) Card2(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
          shadow: card,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Padding(padding: EdgeInsets.only(top: 6), child: T('What to do next', size: 16, w: 800)),
            nextRow('k563048', 'Share this with Dr. Meera Rao', 'Follow-up due in December', 'Book', 'DocProfile', line: false),
            nextRow('k5e70c7', 'Retest HbA1c in 3 months', 'Around 14 February 2027', 'Remind', 'LabTest'),
            nextRow('k5fe844', 'Keep taking all 3 medicines', 'Refill Telmisartan in 3 days', 'Refill', 'Refill'),
          ]),
        ),
        if (!visualsOnly) questions(const [
          'Is my HbA1c of 7.4 a reason to change Metformin?',
          'Should the Atorvastatin dose go up, since LDL is still 132?',
          'How often should I check sugar at home?'
        ]),
      ];
    }
    final badF = fs.where((f) => f.flag != 'normal').toList();
    final when = DateFormat('d MMMM yyyy').format(clock().add(const Duration(days: 90)));
    String vu(Finding f) => f.unit.isEmpty ? f.value : '${f.value} ${f.unit}';
    final qs = <String>[
      for (final f in badF.take(2)) 'Is my ${f.name} of ${vu(f)} something I should act on?',
      if (badF.isNotEmpty) 'What can I change in my daily routine to improve it?',
      'When should I repeat these tests?',
      'Do any of my medicines affect these results?',
    ].take(3).toList();
    return [
      if (fs.isNotEmpty) ...[
        const T('All results', size: 17, w: 800, ls: -0.01),
        grid([
          for (final f in fs.take(8))
            resultCard('k66423d', f.name, f.value, f.unit, f.flag == 'normal',
                (hist[f.name]?.points.length ?? 0) > 1 ? TrendChart(hist[f.name]!, labels: false) : const SizedBox()),
        ]),
        if (!visualsOnly) _compareRow(card),
      ],
      if (!visualsOnly) Card2(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        shadow: card,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(padding: EdgeInsets.only(top: 6), child: T('What to do next', size: 16, w: 800)),
          nextRow('k563048', 'Share this with your doctor', 'Bring it to your next visit', 'Book', 'DocProfile', line: false),
          badF.isEmpty
              ? nextRow('k5e70c7', 'Everything looks fine', 'A yearly check-up is enough', 'Remind', 'LabTest')
              : nextRow('k5e70c7', 'Retest ${badF.first.name} in 3 months', 'Around $when', 'Remind', 'LabTest'),
        ]),
      ),
      if (fs.isNotEmpty && !visualsOnly) questions(qs),
    ];
  }
}

/// AI reading the report: steps tick through, value chips pop, then it opens the analysis.
class AnalysingScreen extends StatefulWidget {
  const AnalysingScreen({super.key});

  @override
  State<AnalysingScreen> createState() => _AnalysingScreenState();
}

class _AnalysingScreenState extends State<AnalysingScreen> with TickerProviderStateMixin {
  late final AnimationController _p = AnimationController(vsync: this, duration: const Duration(milliseconds: 6000));
  late final AnimationController _scan = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  late final AnimationController _ring = AnimationController(vsync: this, duration: const Duration(seconds: 12));
  int _last = 0;

  static const _steps = [
    ('kf6efbc', 'Reading the document', 'Found 8 values on 2 pages'),
    ('k1f0d46', 'Checking against healthy ranges', 'Adjusted for age 62, male'),
    ('k46a690', 'Comparing with past results', 'August 2026 report found'),
    ('k319a89', 'Writing your summary', 'In plain language'),
  ];

  @override
  void initState() {
    super.initState();
    if (motionOff) return;
    _scan.repeat(reverse: true);
    _ring.repeat();
    _p.addListener(() {
      final s = (_p.value * 4).floor().clamp(0, 3);
      if (s != _last) {
        _last = s;
        HapticFeedback.lightImpact();
      }
      setState(() {});
    });
    _p.forward().whenComplete(() {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      replace(context, 'Analysis');
    });
  }

  @override
  void dispose() {
    _p.dispose();
    _scan.dispose();
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final v = _p.value;
    final active = (v * 4).floor().clamp(0, 3);
    Widget chip(double left, double topPx, double at, String n, String val, Color c) {
      final shown = motionOff || v >= at;
      return Positioned(
        left: left,
        top: topPx,
        child: AnimatedScale(
          scale: shown ? 1 : 0.6,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutBack,
          child: AnimatedOpacity(
            opacity: shown ? 1 : 0,
            duration: const Duration(milliseconds: 250),
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), boxShadow: [sh(0, 8, 18, kInk14)]),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: c)),
                const SizedBox(width: 6),
                T(n, size: 12, w: 700),
                const SizedBox(width: 6),
                T(val, size: 12, w: 700, color: c),
              ]),
            ),
          ),
        ),
      );
    }

    return scene(children: [
      const SoftBackdrop(),
      Positioned(
        top: top + 18,
        left: 20,
        right: 20,
        child: Row(children: [
          IconBtn('k4b8ed7', label: 'Cancel', onTap: () => back(context)),
          const Spacer(),
          Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
                color: kWhite85,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white),
                boxShadow: [sh(0, 6, 16, kInk07)]),
            child: const Row(
                children: [Sv('kb2193c', size: 14, color: kInk2), SizedBox(width: 6), T('Encrypted', size: 13, w: 700, color: kInk2)]),
          ),
          const Spacer(),
          const SizedBox(width: 44),
        ]),
      ),
      Positioned(
        top: top + 64,
        left: 0,
        right: 0,
        child: Center(
          child: SizedBox(
            width: 300,
            height: 300,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: 30,
                top: 40,
                child: Container(
                    width: 240,
                    height: 240,
                    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [kHalo45, kHalo00]))),
              ),
              Positioned(
                left: 45,
                top: 55,
                child: RotationTransition(
                    turns: _ring,
                    child: const SizedBox(
                        width: 210,
                        height: 210,
                        child: Dashed(circle: true, color: kAzure35, dash: 5.5, gap: 5.5, child: SizedBox.expand()))),
              ),
              Positioned(
                left: 35,
                top: 30,
                child: SizedBox(
                  width: 230,
                  height: 230,
                  child: Stack(children: [
                    const MascotFrames([
                      '8e87d77bd9935fe9245a22fa339f1f3f.png',
                      'd85e4e1c6529a3622d2042204de59656.png',
                      '3569b2ad85c2b6a29ab8c99e860d5442.png'
                    ], size: 220, halo: kWhite00),
                    Positioned(
                      left: 62,
                      top: 136,
                      width: 104,
                      height: 62,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: AnimatedBuilder(
                          animation: _scan,
                          builder: (_, __) => Stack(children: [
                            Positioned(
                              left: 0,
                              right: 0,
                              top: -14 + 76 * _scan.value,
                              height: 14,
                              child: const DecoratedBox(
                                decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [Color(0x007FD8F5), Color(0x8C7FD8F5), Color(0x007FD8F5)])),
                              ),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
              chip(2, 92, 0.12, 'HbA1c', '7.4%', kOrange),
              chip(196, 70, 0.38, 'LDL', '132', kOrange),
              chip(206, 200, 0.62, 'eGFR', '88', kLive),
            ]),
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: GlassSheet(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const T('Analysing your report', size: 24, w: 800, lh: 1.2, ls: -0.02),
            const SizedBox(height: 6),
            const T('HbA1c and lipid profile · for Papa', size: 14, color: kBody),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: Container(
                height: 6,
                color: kBorder,
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: v,
                  child: Container(decoration: const BoxDecoration(gradient: LinearGradient(colors: [kAzure, kSapphire]))),
                ),
              ),
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < 4; i++)
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: Row(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      color: i < active ? kGreenTint : (i == active ? null : kBg),
                      gradient: i == active
                          ? const LinearGradient(begin: Alignment(-0.5, -1), end: Alignment(0.5, 1), colors: [kAzure, kSapphire])
                          : null,
                      boxShadow: i == active ? activeShadow : const [],
                    ),
                    child: Center(
                      child: i < active
                          ? const Sv('k4bdee8', size: 19, color: kGreen)
                          : Sv(_steps[i].$1, size: 19, color: i == active ? Colors.white : kFaint),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T(_steps[i].$2, size: 15, w: 700, color: i <= active ? kInk : kMuted),
                      T(_steps[i].$3, size: 13, color: kSub),
                    ]),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    ]);
  }
}

/// The sample report as it is shared; used by tests.
@visibleForTesting
ReportShare sampleReportShare() => _shareFor(_Data.papa);

/// Captures the open Analysis screen's report with its pictures; for tests.
@visibleForTesting
Future<ReportShare> debugCaptureReport(State<AnalysisScreen> s) {
  final st = s as _AnalysisScreenState;
  final l = st._last!;
  return st._capture(l.$1, l.$2, l.$3);
}
