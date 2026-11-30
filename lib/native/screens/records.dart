import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../kit/kit.dart';
import '../kit/rx_paper.dart';
import '../nav.dart';

enum _Kind { rx, report, insight }

class _Rec {
  const _Rec(this.kind, this.title, this.sub, this.badge, this.date, this.who, this.month, this.to, {this.badgeTone = 0});
  final _Kind kind;
  final String title;
  final String sub;
  final String badge;
  final String date;
  final String who;
  final String month;
  final String to;

  /// 0 good, 1 warning, 2 neutral
  final int badgeTone;
}

const _records = [
  _Rec(_Kind.rx, 'Dr. Rohan Verma', 'Video consult · e-prescription', 'Valid', '26 Nov', 'Rajesh Sharma', 'NOVEMBER 2026', 'DocSummary'),
  _Rec(_Kind.rx, 'Dr. Meera Rao', 'Hypertension, diabetes review', 'Valid', '18 Nov', 'Rajesh Sharma', 'NOVEMBER 2026', 'RxViewer'),
  _Rec(_Kind.report, 'HbA1c and lipid profile', 'Thyrocare', '2 flagged', '14 Nov', 'Rajesh Sharma', 'NOVEMBER 2026', 'Analysis', badgeTone: 1),
  _Rec(_Kind.rx, 'Dr. Kavita Iyer', 'Bone health', 'Valid', '10 Nov', 'Sunita Sharma', 'NOVEMBER 2026', 'RxViewer'),
  _Rec(_Kind.rx, 'Dr. Arjun Menon', 'Throat infection', 'Expired', '02 Oct', 'Ananya Sharma', 'OCTOBER 2026', 'RxViewer', badgeTone: 2),
  _Rec(_Kind.report, 'Vitamin D and calcium', 'Dr. Lal PathLabs', 'Normal', '28 Sep', 'Sunita Sharma', 'SEPTEMBER 2026', 'Analysis'),
  _Rec(_Kind.insight, 'Vitamin D and calcium', 'Insights · all normal', 'Normal', '28 Sep', 'Sunita Sharma', 'SEPTEMBER 2026', 'Analysis'),
];

class RecordsScreen extends StatefulWidget {
  const RecordsScreen({super.key});

  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  String _who = 'Everyone';
  int _tab = 0;
  String _q = '';

  List<_Rec> get _shown => [
        for (final r in _records)
          if ((_who == 'Everyone' || r.who.startsWith(_who)) &&
              (_tab == 0 || (_tab == 1 && r.kind == _Kind.rx) || (_tab == 2 && r.kind == _Kind.report) || (_tab == 3 && r.kind == _Kind.insight)) &&
              (_q.isEmpty || '${r.title} ${r.sub}'.toLowerCase().contains(_q.toLowerCase())))
            r,
      ];

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final shown = _shown;
    final months = <String>[for (final r in shown) if (!shown.takeWhile((x) => x != r).any((x) => x.month == r.month)) r.month];
    final pad = MediaQuery.paddingOf(context).bottom;
    return Stack(children: [
      NScreen(
        underStatusBar: true,
        darkTop: true,
        extraBottom: 96,
        onRefresh: () => Future<void>.delayed(const Duration(milliseconds: 800)),
        slivers: [
          SliverToBoxAdapter(child: _hero(context, top)),
          box(_segments(), t: 20),
          if (_tab == 0 && (_who == 'Everyone' || _who == 'Rajesh') && _q.isEmpty) box(_attention(context), t: 18),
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
          if (shown.isEmpty)
            box(
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: T('No records match', size: 15, w: 600, color: kSub, align: TextAlign.center),
              ),
              t: 18,
            ),
          box(
            const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Sv('k0ca4e9', size: 15, color: kSub),
              SizedBox(width: 8),
              T('Stored securely. Only your family can see these.', size: 13, color: kSub),
            ]),
            t: 18,
          ),
        ],
      ),
      Positioned(
        right: 20,
        bottom: pad > 60 ? pad + 16 : pad + 102,
        child: FadeIn(
          delay: const Duration(milliseconds: 300),
          child: Tap(
            onTap: () => go(context, 'RxUpload'),
            child: Container(
              height: 52,
              padding: const EdgeInsets.fromLTRB(16, 0, 20, 0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: const LinearGradient(
                  begin: Alignment(-0.6, -1),
                  end: Alignment(0.6, 1),
                  colors: [Color(0xFF2C5A97), Color(0xFF193A65), Color(0xFF10243E)],
                  stops: [0, 0.6, 1],
                ),
                boxShadow: [sh(0, 14, 30, const Color(0x5910243E))],
              ),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Sv('k31dfe5', size: 20, color: Colors.white),
                SizedBox(width: 8),
                T('Analyse', size: 15, w: 800, color: Colors.white),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _hero(BuildContext context, double top) => Stack(clipBehavior: Clip.none, children: [
        const Positioned(left: 0, right: 0, top: -600, height: 640, child: ColoredBox(color: Color(0xFF0C1D33))),
        Container(
          padding: EdgeInsets.fromLTRB(20, 22 + top, 0, 22),
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0C1D33), Color(0xFF10243E), Color(0xFF142E52)],
              stops: [0, 0.55, 1],
            ),
          ),
          foregroundDecoration: const BoxDecoration(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            gradient: RadialGradient(center: Alignment(0.7, -1), radius: 1, colors: [Color(0x992A5590), Color(0x002A5590)]),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.only(right: 20),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const T('Records', size: 28, w: 800, ls: -0.025, color: Colors.white),
                    const SizedBox(height: 2),
                    T('${_records.length} records for your family', size: 14, color: const Color(0xFFC9D6EA)),
                  ]),
                ),
                Tap(
                  scale: 0.94,
                  onTap: () => go(context, 'RxUpload'),
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Sv('kafd43e', size: 17, color: kSapphire),
                      SizedBox(width: 6),
                      T('Add', size: 14, w: 800, color: kSapphire),
                    ]),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.only(right: 20),
              child: Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: const Color(0x12FFFFFF),
                  border: Border.all(color: const Color(0x1FFFFFFF)),
                ),
                child: Row(children: [
                  const Sv('kd4661a', size: 19, color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _q = v),
                      style: ts(size: 15, color: Colors.white),
                      cursorColor: Colors.white,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration.collapsed(
                        hintText: 'Search doctors, tests, medicines',
                        hintStyle: ts(size: 15, color: const Color(0xFFA9B7CB)),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.only(right: 20),
                children: [
                  _person('Everyone', null),
                  _person('Papa', personAvatar('Rajesh Sharma', size: 24, fontSize: 10), key: 'Rajesh'),
                  _person('Maa', personAvatar('Sunita Sharma', size: 24, fontSize: 10), key: 'Sunita'),
                  _person('You', personAvatar('Ananya Sharma', size: 24, fontSize: 10), key: 'Ananya'),
                ],
              ),
            ),
          ]),
        ),
      ]);

  Widget _person(String label, Widget? avatar, {String? key}) {
    final k = key ?? label;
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
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 38,
          padding: EdgeInsets.fromLTRB(avatar == null ? 14 : 6, 0, 12, 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: on ? Colors.white : const Color(0x0FFFFFFF),
            border: Border.all(color: on ? Colors.white : const Color(0x2EFFFFFF)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (avatar != null) ...[avatar, const SizedBox(width: 8)],
            T(label, size: 14, w: 700, color: on ? kInk : const Color(0xFFE7EBF2)),
          ]),
        ),
      ),
    );
  }

  Widget _segments() {
    const labels = ['All', 'Prescriptions', 'Reports', 'Insights'];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: const Color(0xFFE7EBF2), borderRadius: BorderRadius.circular(16)),
      child: LayoutBuilder(builder: (context, c) {
        final w = (c.maxWidth - 12) / 4;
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
                  boxShadow: [sh(0, 4, 12, const Color(0x1A10243E))],
                ),
              ),
            ),
            Row(children: [
              for (var i = 0; i < 4; i++) ...[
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
                        child: T(labels[i], size: 13, w: 700, color: i == _tab ? kInk : kSub),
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

  Widget _attention(BuildContext context) => Tap(
        scale: 0.98,
        onTap: () => go(context, 'Analysis'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFFDF6EE),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFF3DFC6)),
          ),
          child: HStack(gap: 12, [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: const Center(child: Sv('k9839a0', size: 19, color: Color(0xFF995800))),
            ),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T('2 results need attention', size: 15, w: 700),
                T('Papa’s HbA1c and LDL cholesterol', size: 13, color: kSub),
              ]),
            ),
            const Sv('k50406a', size: 18),
          ]),
        ),
      );

  Widget _row(BuildContext context, _Rec r) {
    final (kindLabel, kindColor) = switch (r.kind) {
      _Kind.rx => ('PRESCRIPTION', kSapphire),
      _Kind.report => ('LAB REPORT', const Color(0xFF1E6B45)),
      _Kind.insight => ('INSIGHTS', const Color(0xFF2B7772)),
    };
    final (bBg, bFg) = switch (r.badgeTone) {
      1 => (const Color(0xFFFDF1E4), const Color(0xFF995800)),
      2 => (const Color(0xFFEEF2F7), kSub),
      _ => (const Color(0xFFE3F1EA), const Color(0xFF1E6B45)),
    };
    final thumb = switch (r.kind) {
      _Kind.rx => RxPaper.thumb(),
      _Kind.report => reportThumb(),
      _Kind.insight => Container(
          width: 52,
          height: 64,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: const LinearGradient(
              begin: Alignment(-0.6, -1),
              end: Alignment(0.6, 1),
              colors: [Color(0xFF2C5A97), Color(0xFF193A65), Color(0xFF10243E)],
              stops: [0, 0.6, 1],
            ),
            boxShadow: [sh(0, 4, 12, const Color(0x40193A65))],
          ),
          child: const Center(child: Sv('k91d6a4', size: 24, color: Colors.white)),
        ),
    };
    return Tap(
      scale: 0.98,
      onTap: () => go(context, r.to),
      child: Card2(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
        child: HStack(gap: 14, [
          thumb,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(kindLabel, size: 12, w: 800, ls: 0.06, color: kindColor),
              const SizedBox(height: 2),
              T(r.title, size: 15, w: 700, ellipsis: true),
              T(r.sub, size: 13, color: kSub, ellipsis: true),
              const SizedBox(height: 6),
              Row(children: [
                Pill(r.badge, bg: bBg, fg: bFg, size: 11, h: 22, padX: 8, w: 800),
                const SizedBox(width: 8),
                T(r.date, size: 12, w: 600, color: kMuted),
              ]),
            ]),
          ),
          personAvatar(r.who, size: 30, fontSize: 10),
        ]),
      ),
    );
  }
}
