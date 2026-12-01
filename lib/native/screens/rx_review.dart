import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../kit/kit.dart';
import '../kit/rx_paper.dart';
import '../nav.dart';
import 'rx_camera.dart';

class RxReviewScreen extends StatefulWidget {
  const RxReviewScreen({super.key});

  @override
  State<RxReviewScreen> createState() => _RxReviewScreenState();
}

class _RxReviewScreenState extends State<RxReviewScreen> {
  int _pages = 1;
  String _who = 'Papa';
  int _mode = 0;
  String _address = 'Flat 302, 5th Block, Koramangala';
  String _label = 'Home';

  Future<void> _delete(int i) async {
    final ok = await confirm(context, 'Remove page ${i + 1}?', 'You can add it again with the camera.', ok: 'Remove', destructive: true);
    if (!ok || !mounted) return;
    setState(() => _pages = _pages - 1);
    if (_pages == 0) back(context);
  }

  void _pickAddress() {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Deliver to'),
        actions: [
          for (final a in const [
            ('Home', 'Flat 302, 5th Block, Koramangala'),
            ('Papa’s home', '14, 2nd Cross, Jayanagar 4th Block'),
            ('Office', 'WeWork Galaxy, Residency Road'),
          ])
            CupertinoActionSheetAction(
              onPressed: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _label = a.$1;
                  _address = a.$2;
                });
                Navigator.pop(ctx);
              },
              child: Text('${a.$1} · ${a.$2}', style: const TextStyle(fontSize: 16)),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(isDefaultAction: true, onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return NScreen(
      headerHeight: 84,
      header: TopBar(title: 'Review and send', titleSize: 19, sub: '$_pages ${_pages == 1 ? 'page' : 'pages'} added'),
      bottom: BottomBar(
        child: PrimaryButton(
          'Send for verification',
          trailingArrow: true,
          enabled: _pages > 0,
          onTap: () {
            HapticFeedback.mediumImpact();
            go(context, 'RxVerify');
          },
        ),
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: SizedBox(
              height: 192,
              child: ListView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  for (var i = 0; i < _pages; i++) ...[
                    _page(i),
                    const SizedBox(width: 10),
                  ],
                  if (_pages < 3)
                    Tap(
                      scale: 0.95,
                      onTap: () async {
                        final added = await Navigator.of(context, rootNavigator: true).push<bool>(
                          CupertinoPageRoute(fullscreenDialog: true, builder: (_) => const RxCameraScreen(addPage: true)),
                        );
                        if (added == true && mounted && _pages < 3) setState(() => _pages++);
                      },
                      child: const Dashed(
                        fill: Colors.white,
                        child: SizedBox(
                          width: 112,
                          height: 176,
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Sv('kb52136', size: 22, color: kSapphire),
                            SizedBox(height: 6),
                            T('Add page', size: 14, w: 700, color: kSapphire),
                            SizedBox(height: 2),
                            T('Up to 3', size: 12, w: 600, color: kSub),
                          ]),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        box(
          VStack(gap: 22, [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: kGreenTint, borderRadius: BorderRadius.circular(16)),
              child: const Row(children: [
                Sv('k7be1dd', size: 20, color: kGreen),
                SizedBox(width: 10),
                Expanded(
                  child: Rt([R('Looks clear. ', w: 700, color: kGreen), R('Doctor, date and 3 medicines found.')],
                      size: 14, color: Color(0xFF2F5C45)),
                ),
              ]),
            ),
            VStack(gap: 12, [
              const T('Who is this for?', size: 17, w: 800),
              HStack(gap: 10, [
                for (final p in const [('You', 'AS'), ('Papa', 'RS'), ('Maa', 'SS')]) Expanded(child: _person(p.$1, p.$2)),
              ]),
            ]),
            VStack(gap: 12, [
              const T('What should we do next?', size: 17, w: 800),
              _option(0, 'k4e802e', 'Order everything prescribed', 'The full course, in the quantities your doctor wrote', tag: 'FASTEST'),
              _option(1, 'k5f96a8', 'Let me choose medicines', 'Pick medicines and quantities in your cart'),
            ]),
            Tap(
              scale: 0.98,
              onTap: _pickAddress,
              child: Card2(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: HStack(gap: 12, [
                  IconTile('kaa5704'),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('Deliver to $_label', size: 13, color: kSub),
                      T(_address, size: 15, w: 700, maxLines: 1, ellipsis: true),
                    ]),
                  ),
                  const T('Change', size: 14, w: 700, color: kSapphire),
                ]),
              ),
            ),
          ]),
          t: 18,
          b: 20,
        ),
      ],
    );
  }

  Widget _page(int i) => Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: kFog, borderRadius: BorderRadius.circular(18)),
        child: Stack(children: [
          Container(
            width: 120,
            height: 160,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), boxShadow: [sh(0, 6, 16, kInk14)]),
            child: const FittedBox(fit: BoxFit.fitWidth, alignment: Alignment.topCenter, child: RxPaper()),
          ),
          Positioned(
            left: 6,
            bottom: 6,
            child: Pill('Page ${i + 1}', bg: kInk82, fg: Colors.white, padX: 8),
          ),
          Positioned(
            right: 0,
            top: 0,
            child: Tap(
              scale: 0.88,
              onTap: () => _delete(i),
              // 44pt touch area around a 30pt badge.
              child: Padding(
                padding: const EdgeInsets.all(7),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: kInk82),
                  child: const Center(child: Sv('k983d2c', size: 14, color: Colors.white)),
                ),
              ),
            ),
          ),
        ]),
      );

  Widget _person(String name, String initials) {
    final on = _who == name;
    return Tap(
      scale: 0.95,
      onTap: () => setState(() => _who = name),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        height: 52,
        decoration: BoxDecoration(
          color: on ? kSapphire : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: on ? kSapphire : kBorder, width: 1.5),
          boxShadow: on ? [sh(0, 10, 20, kSapphire25)] : const [],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(shape: BoxShape.circle, color: on ? kWhite18 : kBlueTint),
            child: Center(child: T(initials, size: 11, w: 800, color: on ? Colors.white : kSapphire)),
          ),
          const SizedBox(width: 8),
          T(name, size: 15, w: 700, color: on ? Colors.white : kInk),
        ]),
      ),
    );
  }

  Widget _option(int i, String icon, String title, String sub, {String? tag}) {
    final on = _mode == i;
    return Tap(
      scale: 0.98,
      onTap: () => setState(() => _mode = i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: on ? kSapphire : Colors.white, width: 1.5),
          boxShadow: [on ? sh(0, 8, 20, kSapphire12) : sh(0, 6, 18, kInk05)],
        ),
        child: HStack(gap: 12, [
          IconTile(icon),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: T(title, size: 15, w: 700)),
                if (tag != null) ...[
                  const SizedBox(width: 8),
                  Pill(tag, bg: kGreenTint, fg: kGreen, size: 11, w: 800, h: 20, padX: 7),
                ],
              ]),
              const SizedBox(height: 2),
              T(sub, size: 13, color: kSub),
            ]),
          ),
          NRadio(value: on),
        ]),
      ),
    );
  }
}
