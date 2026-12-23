import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../data/session.dart';

import '../../core/providers.dart';
import '../data/last_order.dart';
import '../data/order.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../kit/svgs_data.dart';
import '../nav.dart';

class RxDeliveredScreen extends ConsumerStatefulWidget {
  const RxDeliveredScreen({super.key});

  @override
  ConsumerState<RxDeliveredScreen> createState() => _RxDeliveredScreenState();
}

class _RxDeliveredScreenState extends ConsumerState<RxDeliveredScreen> {
  int _stars = 0;
  final Set<String> _tags = {};

  @override
  void initState() {
    super.initState();
    final id = lastOrderId;
    if (id != null && ref.read(sampleModeProvider)) {
      ref.read(apiClientProvider).send('POST', '/_sim/orders/$id/status', body: {'status': 'delivered'}).catchError((_) => null);
    }
    if (!motionOff) HapticFeedback.heavyImpact();
  }

  static const _tagCodes = {'On time': 'on_time', 'Well packed': 'well_packed', 'Polite partner': 'polite_partner', 'Correct medicines': 'correct_items'};

  void _done() {
    HapticFeedback.mediumImpact();
    final id = lastOrderId;
    if (_stars > 0 && id != null) {
      ref
          .read(apiClientProvider)
          .send('POST', '/orders/$id/rating', body: {'rating': _stars, 'tags': [for (final t in _tags) _tagCodes[t]]})
          .catchError((_) => null);
    }
    if (_stars > 0) toast(context, 'Thanks for rating your delivery');
    go(context, 'Orders');
  }

  @override
  Widget build(BuildContext context) {
    final sample = ref.watch(sampleModeProvider);
    final who = ref.watch(lastOrderProvider).valueOrNull?.who ?? (sample ? 'Papa' : '');
    final info = (!sample && lastOrderId != null) ? ref.watch(orderProvider(lastOrderId!)).valueOrNull : null;
    final at = info?.deliveredAt;
    String clock12(DateTime t) => '${t.hour % 12 == 0 ? 12 : t.hour % 12}:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
    final line = sample
        ? 'Handed to $who at 6:52 PM · 38 min early'
        : (who.isEmpty ? '' : (at == null ? 'Handed to $who' : 'Handed to $who at ${clock12(at)}'));
    const hints = ['Tap a star to rate', 'Sorry about that', 'Not great', 'Okay', 'Good', 'Loved it'];
    return SuccessScene(
      title: 'Delivered',
      subtitle: T(line.isEmpty ? 'Your order was delivered' : line, size: 14, color: kBody),
      onClose: () => go(context, 'Home'),
      sheet: VStack(gap: 18, [
        Column(children: [
          const T('How was your delivery?', size: 17, w: 800),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 1; i <= 5; i++)
              Tap(
                scale: 0.8,
                haptic: false,
                onTap: () {
                  HapticFeedback.selectionClick();
                  if (i == 5) HapticFeedback.mediumImpact();
                  setState(() => _stars = i);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                  child: AnimatedScale(
                    scale: i <= _stars ? 1.08 : 1,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutBack,
                    child: SvgPicture.string(
                      i <= _stars ? kSvgs['k28075a']!.replaceAll('#FFFFFF', '#F2B544').replaceAll('#C3CEDD', '#E0A43A') : kSvgs['k28075a']!,
                      width: 38,
                      height: 38,
                    ),
                  ),
                ),
              ),
          ]),
          SizedBox(
            height: 18,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: T(hints[_stars], key: ValueKey(_stars), size: 13, w: 700, color: kSub),
            ),
          ),
        ]),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          for (final t in const ['On time', 'Well packed', 'Polite partner', 'Correct medicines'])
            Choice(
              t,
              selected: _tags.contains(t),
              h: 36,
              size: 13,
              padX: 14,
              onTap: () => setState(() => _tags.contains(t) ? _tags.remove(t) : _tags.add(t)),
            ),
        ]),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(18)),
          child: HStack(gap: 12, [
            IconTile('kaac9a5', tone: Tone.white),
            Expanded(
              child: Rt([
                const R('Refill reminder set\n', w: 700, color: kInk),
                R('We’ll remind you on 23 Dec, 3 days before $who runs out'),
              ], size: 13, lh: 1.45, color: kInk2),
            ),
          ]),
        ),
        PrimaryButton('Done', onTap: _done),
      ]),
    );
  }
}
