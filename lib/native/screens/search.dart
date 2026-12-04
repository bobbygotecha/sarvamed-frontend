import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/catalog.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.initial = 'telmi'});
  final String initial;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _q = TextEditingController(text: widget.initial);

  /// True for a beat after each keystroke, while results "load".
  bool _searching = false;
  Timer? _settle;

  void _typed(String _) {
    _settle?.cancel();
    setState(() => _searching = !motionOff);
    _settle = Timer(const Duration(milliseconds: 260), () {
      if (mounted) setState(() => _searching = false);
    });
  }

  @override
  void dispose() {
    _settle?.cancel();
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim();
    final res = ref.watch(medSearchProvider(q.toLowerCase()));
    final r = res.valueOrNull ?? const <Med>[];
    final loading = _searching || (res.isLoading && !res.hasValue);
    return NScreen(
      headerHeight: 80,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
        child: Row(children: [
          const BackSquare(),
          const SizedBox(width: 10),
          Expanded(
            child: LiquidGlass(
              height: 48,
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
              child: Row(children: [
                const Sv('k058f30', size: 19, color: kSub),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    scrollPadding: kFieldScrollPadding,
                    controller: _q,
                    autofocus: widget.initial.isEmpty,
                    onChanged: _typed,
                    textInputAction: TextInputAction.search,
                    style: ts(size: 16),
                    cursorColor: kSapphire,
                    decoration: InputDecoration.collapsed(hintText: tr('Search medicines'), hintStyle: ts(size: 16, color: kMuted)),
                  ),
                ),
                if (q.isNotEmpty)
                  Tap(
                    scale: 0.88,
                    label: 'Clear search',
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _q.clear();
                      setState(() {});
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(7),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: kBlueTint),
                        child: const Center(child: Sv('kbc0e00', size: 14, color: kBody)),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      ),
      slivers: [
        if (q.isNotEmpty && !loading) box(T('${r.length} result${r.length == 1 ? '' : 's'} for “$q”', size: 13, w: 700, color: kSub), t: 10),
        if (q.isEmpty)
          box(
            VStack(gap: 12, [
              const T('Popular searches', size: 13, w: 700, color: kSub),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in const ['Paracetamol', 'Telmisartan', 'Metformin', 'Vitamin D3', 'Cetirizine', 'Pantoprazole'])
                  Choice(s, selected: false, onTap: () {
                    _q.text = s.toLowerCase();
                    setState(() {});
                  }),
              ]),
            ]),
            t: 10,
          ),
        if (loading && q.isNotEmpty)
          for (var i = 0; i < 3; i++) box(const SkeletonCard(), t: 12)
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            sliver: SliverList.separated(
              itemCount: r.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (c, i) => FadeIn(key: ValueKey(r[i].name), delay: Duration(milliseconds: 30 * i), child: _row(c, r[i])),
            ),
          ),
        if (q.isNotEmpty && r.isEmpty && !loading && res.hasError)
          box(SwaraEmpty('Couldn’t search right now', body: 'Check your connection and try again.'))
        else if (q.isNotEmpty && r.isEmpty && !loading)
          box(
            const SwaraEmpty('No medicines found', body: 'Try the salt name, or upload a prescription.'),
          ),
      ],
    );
  }

  Widget _row(BuildContext context, Med m) => Tap(
        scale: 0.98,
        onTap: () {
          ref.read(selectedMedProvider.notifier).state = m.id;
          go(context, 'MedDetail');
        },
        child: Card2(
          padding: const EdgeInsets.all(14),
          child: HStack(gap: 12, [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(16)),
              child: const Center(child: Sv('k10f0a7', size: 28)),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(m.name, size: 15, w: 700),
                T('${m.brand} · ${m.maker} · ${m.pack}', size: 13, color: kSub),
                const SizedBox(height: 6),
                Row(children: [
                  T('₹${m.price}', size: 15, w: 800),
                  if (m.mrp != null) ...[const SizedBox(width: 6), T('₹${m.mrp}', size: 13, color: kMuted, decoration: TextDecoration.lineThrough)],
                  const SizedBox(width: 8),
                  if (m.rx) const Pill('Rx', bg: kAmberTint, fg: kAmber, w: 800, padX: 9),
                ]),
              ]),
            ),
            const Sv('k619d45', size: 18, color: kFaint),
          ]),
        ),
      );
}
