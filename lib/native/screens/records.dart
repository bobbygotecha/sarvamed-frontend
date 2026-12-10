import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/live_config.dart';
import '../data/family.dart';
import '../data/records.dart';
import '../data/session.dart';
import '../kit/actions.dart';
import '../kit/hero.dart';
import '../kit/kit.dart';
import '../kit/native_glass.dart';
import '../kit/scenes.dart';
import '../kit/search_header.dart';
import '../kit/rx_paper.dart';
import '../nav.dart';
import '../share/rx_share.dart';
import 'analysis.dart' show shareMemberReport;

class RecordsScreen extends ConsumerStatefulWidget {
  const RecordsScreen({super.key, this.search = false});

  /// Opened from the footer's search bar: a search field over the list.
  final bool search;

  @override
  ConsumerState<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends ConsumerState<RecordsScreen> {
  int? _who; // a family member id; null is everyone
  int _tab = 0;
  String _q = '';
  final _qc = TextEditingController();

  @override
  void dispose() {
    _qc.dispose();
    super.dispose();
  }
  Map<int, Member> _people = const {};

  List<HealthRecord> _shown(List<HealthRecord> all) {
    final pool = _tab == 3 && !widget.search
        ? [
            for (final r in all)
              if (r.kind == RecordKind.report && r.hasResults) r.asInsight()
          ]
        : [
            for (final r in all)
              if (_tab == 0 || (_tab == 1 && r.kind == RecordKind.prescription) || (_tab == 2 && r.kind == RecordKind.report)) r
          ];
    final q = _q.toLowerCase();
    return [
      for (final r in pool)
        if ((_who == null || r.memberId == _who) &&
            (q.isEmpty || '${r.title} ${r.summary} ${r.source} ${_people[r.memberId]?.name ?? ''}'.toLowerCase().contains(q))) r
    ];
  }

  void _open(BuildContext context, HealthRecord r) {
    if (r.kind == RecordKind.report || r.kind == RecordKind.insight) analysisMemberId = r.memberId;
    go(context, r.screen);
  }

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(recordsProvider);
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    _people = {for (final m in family) m.id: m};
    final all = records.valueOrNull ?? const <HealthRecord>[];
    final shown = _shown(all);
    final flagged = [
      for (final r in shown)
        if (r.kind == RecordKind.report && r.flagged > 0) r
    ];
    final months = <String>[
      for (final r in shown)
        if (!shown.takeWhile((x) => x != r).any((x) => x.month == r.month)) r.month
    ];
    final pad = MediaQuery.paddingOf(context).bottom;
    final live = ref.watch(liveConfigProvider);
    if (_tab == 3 && !live.on(Feature.healthInsights)) _tab = 0;
    if (widget.search) return _searchPage(records, shown, months);
    return Stack(children: [
      NScreen(
        underStatusBar: true,
        darkTop: true,
        extraBottom: 96,
        onRefresh: () async {
          ref.invalidate(familyProvider);
          ref.invalidate(recordsProvider);
          await ref.read(recordsProvider.future);
        },
        slivers: [
          SliverToBoxAdapter(child: _hero(context, all.length, family)),
          box(_segments(), t: 20),
          if (!records.hasValue) ...asyncSlivers(records, onRetry: () => ref.invalidate(recordsProvider), data: (_) => const [], top: 18),
          if (_tab == 0 && _q.isEmpty && flagged.isNotEmpty) box(_attention(context, flagged.first), t: 18),
          for (final m in months) ...[
            box(Label(m), t: 18),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              sliver: SliverList.separated(
                itemCount: shown.where((r) => r.month == m).length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (c, i) => _row(c, shown.where((r) => r.month == m).elementAt(i)),
              ),
            ),
          ],
          if (records.hasValue && shown.isEmpty)
            box(
              const SwaraEmpty('No records match', body: 'Try another person or type, or search a doctor or test name.'),
              t: 18,
            ),
          box(
            const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Sv('k0ca4e9', size: 15, color: kSub),
              SizedBox(width: 8),
              Flexible(child: T('Stored securely. Only your family can see these.', size: 13, color: kSub, align: TextAlign.center)),
            ]),
            t: 18,
          ),
        ],
      ),
      if (live.on(Feature.recordsUpload)) Positioned(
        right: 20,
        bottom: pad > 60 ? pad + 16 : pad + 102,
        child: FadeIn(
          delay: const Duration(milliseconds: 300),
          child: NativeGlassButton(
            label: live.on(Feature.healthInsights) ? 'Analyse' : 'Add',
            iconKey: 'k31dfe5',
            iconColor: Colors.white,
            iconSize: 20,
            ink: Colors.white,
            tint: kGlassNavy,
            onTap: () => go(context, 'RxUpload'),
            fallback: Tap(
              onTap: () => go(context, 'RxUpload'),
              child: LiquidGlass(
                height: 52,
                tint: kGlassNavy,
                padding: const EdgeInsets.fromLTRB(16, 0, 20, 0),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Sv('k31dfe5', size: 20, color: Colors.white),
                  const SizedBox(width: 8),
                  T(live.on(Feature.healthInsights) ? 'Analyse' : 'Add', size: 15, w: 800, color: Colors.white),
                ]),
              ),
            ),
          ),
        ),
      ),
    ]);
  }

  /// The footer's search bar on Records: type a doctor, test, medicine or
  /// person, and matching records appear by month.
  Widget _searchPage(AsyncValue<List<HealthRecord>> records, List<HealthRecord> shown, List<String> months) => NScreen(
        bottom: SearchHeader(controller: _qc, hint: 'Search records', onChanged: (v) => setState(() => _q = v.trim())),
        slivers: [
          box(const T('Records', size: 28, w: 800, ls: -0.025), t: 22),
          if (_q.isEmpty)
            box(const T('Search by doctor, test, medicine or person', size: 14, color: kSub), t: 14)
          else ...[
            if (!records.hasValue) ...asyncSlivers(records, onRetry: () => ref.invalidate(recordsProvider), data: (_) => const [], top: 18),
            for (final m in months) ...[
              box(Label(m), t: 18),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                sliver: SliverList.separated(
                  itemCount: shown.where((r) => r.month == m).length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (c, i) => _row(c, shown.where((r) => r.month == m).elementAt(i)),
                ),
              ),
            ],
            if (records.hasValue && shown.isEmpty)
              box(const SwaraEmpty('No records match', body: 'Try a doctor, test or medicine name.'), t: 18),
          ],
        ],
      );

  Widget _hero(BuildContext context, int count, List<Member> family) => DarkHero(
        radius: 28,
        padding: const EdgeInsets.fromLTRB(20, 22, 0, 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.only(right: 20),
            child: HeroTitle(
              'Records',
              sub: count == 1 ? '1 record for your family' : '$count records for your family',
              trailing: !ref.watch(liveConfigProvider).on(Feature.recordsUpload) ? null : NativeGlassButton(
                label: 'Add',
                iconKey: 'kafd43e',
                iconColor: kSapphire,
                iconSize: 17,
                ink: kSapphire,
                tint: const Color(0xF2FFFFFF),
                dark: true,
                fontSize: 14,
                onTap: () => go(context, 'RxUpload'),
                fallback: Tap(
                  scale: 0.94,
                  onTap: () => go(context, 'RxUpload'),
                  child: const LiquidGlass(
                    height: 44,
                    tint: Color(0xF2FFFFFF),
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Sv('kafd43e', size: 17, color: kSapphire),
                      SizedBox(width: 6),
                      T('Add', size: 14, w: 800, color: kSapphire),
                    ]),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Builder(builder: (context) {
            final people = [...family.where((m) => !m.isSelf), ...family.where((m) => m.isSelf)];
            final drawn = SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.only(right: 20),
                children: [
                  _person('Everyone', null, null),
                  for (final m in people) _person(m.short, personAvatar(m.name, size: 24, fontSize: 10), m.id),
                ],
              ),
            );
            // On iOS 26+, glass chips drawn by iOS.
            return NativeGlassChips(
              labels: ['Everyone', for (final m in people) m.short],
              initials: ['', for (final m in people) _initials(m.name)],
              selected: _who == null ? 0 : people.indexWhere((m) => m.id == _who) + 1,
              onChanged: (i) => setState(() => _who = i == 0 ? null : people[i - 1].id),
              fallback: drawn,
            );
          }),
        ]),
      );

  /// Up to two initials for a chip's avatar.
  static String _initials(String name) =>
      name.split(' ').where((e) => e.isNotEmpty).map((e) => e[0]).take(2).join().toUpperCase();

  Widget _person(String label, Widget? avatar, int? k) {
    final on = _who == k;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Tap(
        scale: 0.95,
        haptic: false,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _who = k);
        },
        child: LiquidGlass(height: 38, radius: 999, tint: on ? const Color(0xF2FFFFFF) : null, dark: true, padding: EdgeInsets.fromLTRB(avatar == null ? 14 : 6, 0, 12, 0), child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (avatar != null) ...[avatar, const SizedBox(width: 8)],
            T(label, size: 14, w: 700, color: on ? kInk : kMist),
          ])),
      ),
    );
  }

  Widget _segments() {
    final labels = ['All', 'Prescriptions', 'Reports', if (ref.watch(liveConfigProvider).on(Feature.healthInsights)) 'Insights'];
    // On iOS 26+, the system segmented control with its sliding glass.
    return NativeSegmented(
      labels: labels,
      selected: _tab,
      onChanged: (i) => setState(() => _tab = i),
      fallback: _drawnSegments(labels),
    );
  }

  Widget _drawnSegments(List<String> labels) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: kMist, borderRadius: BorderRadius.circular(16)),
      child: LayoutBuilder(builder: (context, c) {
        final w = (c.maxWidth - 4.0 * (labels.length - 1)) / labels.length;
        return SizedBox(
          height: 40,
          child: Stack(children: [
            AnimatedPositioned(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              left: _tab * (w + 4),
              top: 0,
              width: w,
              height: 40,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [sh(0, 4, 12, kInk10)],
                ),
              ),
            ),
            Row(children: [
              for (var i = 0; i < labels.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                SizedBox(
                  width: w,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _tab = i);
                    },
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: FittedBox(fit: BoxFit.scaleDown, child: T(labels[i], size: 13, w: 700, color: i == _tab ? kInk : kSub)),
                      ),
                    ),
                  ),
                ),
              ],
            ]),
          ]),
        );
      }),
    );
  }

  Widget _attention(BuildContext context, HealthRecord r) => Tap(
        scale: 0.98,
        onTap: () => _open(context, r),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: kAmberSoft,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: kAmberLine),
          ),
          child: HStack(gap: 12, [
            IconTile('k9839a0', tone: Tone.white, fg: kAmber),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(r.flagged == 1 ? '1 result needs attention' : '${r.flagged} results need attention', size: 15, w: 700),
                T('${_possessive(r.memberId)} ${r.title}', size: 13, color: kSub, ellipsis: true),
              ]),
            ),
            const Sv('k50406a', size: 18),
          ]),
        ),
      );

  String _possessive(int id) {
    final m = _people[id];
    if (m == null) return 'Family';
    return m.isSelf ? 'Your' : '${m.short}’s';
  }

  Widget _row(BuildContext context, HealthRecord r) {
    final (kindLabel, kindColor) = switch (r.kind) {
      RecordKind.prescription => ('PRESCRIPTION', kSapphire),
      RecordKind.report => ('LAB REPORT', kGreen),
      RecordKind.insight => ('INSIGHTS', kTealText),
      RecordKind.other => ('RECORD', kSub),
    };
    final (badge, tone) = r.badge;
    final (bBg, bFg) = switch (tone) {
      1 => (kAmberTint, kAmber),
      2 => (kLine, kSub),
      _ => (kGreenTint, kGreen),
    };
    final thumb = switch (r.kind) {
      RecordKind.prescription || RecordKind.other => RxPaper.thumb(),
      RecordKind.report => reportThumb(),
      RecordKind.insight => Container(
          width: 52,
          height: 64,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: const LinearGradient(
              begin: Alignment(-0.6, -1),
              end: Alignment(0.6, 1),
              colors: [kAzure, kSapphire, kNavy],
              stops: [0, 0.6, 1],
            ),
            boxShadow: [sh(0, 4, 12, kSapphire25)],
          ),
          child: const Center(child: Sv('k91d6a4', size: 24, color: Colors.white)),
        ),
    };
    return Peek(
      actions: [
        PeekAction('Open', CupertinoIcons.doc_text, () => _open(context, r)),
        PeekAction('Share', CupertinoIcons.share, () {
          switch (r.kind) {
            case RecordKind.report when r.hasResults:
              shareMemberReport(context, r.memberId);
            case RecordKind.prescription:
              sharePrescription(context, RxShare.papa);
            default:
              shareText(context, '${r.title} · ${r.summary} (${r.shortDate})');
          }
        }),
        if (r.kind == RecordKind.report && ref.read(liveConfigProvider).on(Feature.healthInsights))
          PeekAction('Analyse with Swara', CupertinoIcons.sparkles, () {
            analysisMemberId = r.memberId;
            go(context, 'Analysing');
          }),
      ],
      child: Tap(
        scale: 0.98,
        onTap: () => _open(context, r),
        child: Card2(
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          child: HStack(gap: 14, [
            thumb,
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(kindLabel, size: 12, w: 800, ls: 0.06, color: kindColor),
                const SizedBox(height: 2),
                T(r.title, size: 15, w: 700, ellipsis: true),
                T(r.summary, size: 13, color: kSub, ellipsis: true),
                const SizedBox(height: 6),
                Row(children: [
                  Pill(badge, bg: bBg, fg: bFg, size: 11, h: 22, padX: 8, w: 800),
                  const SizedBox(width: 8),
                  T(r.shortDate, size: 12, w: 600, color: kMuted),
                ]),
              ]),
            ),
            personAvatar(_people[r.memberId]?.name ?? '?', size: 30, fontSize: 10),
          ]),
        ),
      ),
    );
  }
}
