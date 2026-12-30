import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';
import '../../native/kit/kit.dart';
import 'rider_api.dart';
import 'rider_providers.dart';
import 'rider_theme.dart';
import 'rider_ui.dart';

/// Short day names, Monday first.
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// A week of pay (a pushed page from Today): the total, a bar per day and
/// the days as rows; the arrows go a week back or forward (not past this one).
class RiderEarningsScreen extends ConsumerStatefulWidget {
  const RiderEarningsScreen({super.key, required this.weekStart});

  /// The Monday of the week shown first.
  final DateTime weekStart;

  @override
  ConsumerState<RiderEarningsScreen> createState() => _RiderEarningsScreenState();
}

class _RiderEarningsScreenState extends ConsumerState<RiderEarningsScreen> {
  late DateTime _start = weekStartOf(widget.weekStart);

  void _move(int weeks) => setState(() => _start = DateTime(_start.year, _start.month, _start.day + 7 * weeks));

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final thisWeek = weekStartOf(now);
    final week = ref.watch(riderWeekProvider(_start));
    final isThis = !_start.isBefore(thisWeek);
    final end = DateTime(_start.year, _start.month, _start.day + 6);
    final range = '${DateFormat('d MMM').format(_start)} – ${DateFormat('d MMM').format(end)}';
    return RiderAppearance(
      child: RiderTextScale(
        child: NScreen(
          onRefresh: () async {
            ref.invalidate(riderWeekProvider(_start));
            await ref.read(riderWeekProvider(_start).future).catchError((_) => null);
          },
          headerHeight: 84,
          header: riderTopBar(title: 'Earnings', sub: isThis ? 'This week' : range),
          slivers: [
            box(
              Row(children: [
                RiderIconButton(icon: Icons.chevron_left_rounded, label: 'Previous week', color: kSapphire, onTap: () => _move(-1)),
                Expanded(child: T(isThis ? 'This week' : range, size: 16, w: 800, align: TextAlign.center)),
                if (isThis)
                  const SizedBox(width: kRiderMinTap)
                else
                  RiderIconButton(icon: Icons.chevron_right_rounded, label: 'Next week', color: kSapphire, onTap: () => _move(1)),
              ]),
              t: 4,
            ),
            ...asyncSlivers<RiderWeek?>(
              week,
              onRetry: () => ref.invalidate(riderWeekProvider(_start)),
              skeletons: 2,
              top: 8,
              data: (w) => w == null
                  ? [
                      box(
                        const RiderEmpty(
                          icon: Icons.account_balance_wallet_rounded,
                          title: 'Earnings aren’t ready yet',
                          body: 'Your pay shows here once SarvaMed sets it up.',
                        ),
                        t: 8,
                      ),
                    ]
                  : [
                      box(_WeekTotal(w), t: 8),
                      box(_Bars(w, now: now), t: 12),
                      box(
                        NGroup([
                          for (final d in _fullWeek(w))
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              child: Row(children: [
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    T('${_days[d.date.weekday - 1]} ${DateFormat('d MMM').format(d.date)}', size: 15, w: 700),
                                    T(d.deliveries == 1 ? '1 delivery' : '${d.deliveries} deliveries', size: 13, color: kSub),
                                  ]),
                                ),
                                T(rupeesFromPaise(d.earnings), size: 16, w: 800, color: d.earnings > 0 ? kInk : kFaint),
                              ]),
                            ),
                        ], inset: 16),
                        t: 16,
                      ),
                    ],
            ),
          ],
        ),
      ),
    );
  }
}

/// All seven days, with zeroes where the server sent none.
List<RiderDay> _fullWeek(RiderWeek w) => [
      for (var i = 0; i < 7; i++)
        () {
          final day = DateTime(w.weekStart.year, w.weekStart.month, w.weekStart.day + i);
          for (final d in w.perDay) {
            if (d.date.year == day.year && d.date.month == day.month && d.date.day == day.day) return d;
          }
          return RiderDay(date: day);
        }(),
    ];

class _WeekTotal extends StatelessWidget {
  const _WeekTotal(this.w);
  final RiderWeek w;

  @override
  Widget build(BuildContext context) => Card2(
        color: kGreenTint,
        shadow: const [],
        child: Row(children: [
          const RiderTile(Icons.account_balance_wallet_rounded, tone: Tone.white, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const T('Earned', size: 14, w: 700, color: kGreen),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: T(rupeesFromPaise(w.earnings), key: const ValueKey('rider-week-total'), size: 28, w: 800, ls: -0.02, color: kGreen),
              ),
              T(w.deliveries == 1 ? 'From 1 delivery' : 'From ${w.deliveries} deliveries', size: 13, color: kInk2),
            ]),
          ),
        ]),
      );
}

/// A bar per day, today's in blue.
class _Bars extends StatelessWidget {
  const _Bars(this.w, {required this.now});
  final RiderWeek w;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final days = _fullWeek(w);
    final top = days.fold<int>(0, (m, d) => d.earnings > m ? d.earnings : m);
    return Card2(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
      child: Semantics(
        label: tr('Earnings by day'),
        child: SizedBox(
          height: 150,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final d in days)
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Flexible(
                    child: FractionallySizedBox(
                      heightFactor: top == 0 ? 0.02 : (d.earnings / top).clamp(0.02, 1.0),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: _same(d.date, now) ? kSapphire : (d.earnings > 0 ? kGreen : kLine),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(fit: BoxFit.scaleDown, child: T(_days[d.date.weekday - 1], size: 12, w: 700, color: kSub)),
                ]),
              ),
          ]),
        ),
      ),
    );
  }

  static bool _same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
}
