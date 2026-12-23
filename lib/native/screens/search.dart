import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../data/catalog.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../kit/search_header.dart';
import '../nav.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.initial = ''});
  final String initial;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _q = TextEditingController(text: widget.initial);

  /// What the server is asked for: the field's text once typing pauses, so a
  /// word typed quickly is one request, not one per letter.
  late String _query = widget.initial.trim().toLowerCase();
  Timer? _settle;

  /// The last results shown, kept on screen while the next ones load.
  List<Med> _shown = const [];

  static const _recentKey = 'recent_searches';

  void _typed(String _) {
    _settle?.cancel();
    final next = _q.text.trim().toLowerCase();
    if (next.isEmpty) {
      setState(() => _query = '');
      return;
    }
    setState(() {});
    _settle = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _query = next);
    });
  }

  void _search(String s) {
    _settle?.cancel();
    _q.text = s;
    setState(() => _query = s.trim().toLowerCase());
  }

  List<String> get _recent {
    try {
      final raw = ref.read(keyValueStoreProvider).getString(_recentKey);
      return raw == null ? const [] : (jsonDecode(raw) as List).cast<String>();
    } catch (_) {
      return const [];
    }
  }

  /// Remembers what was searched for when a result is opened.
  void _remember() {
    final q = _q.text.trim();
    if (q.length < 2) return;
    final list = [q, ..._recent.where((r) => r.toLowerCase() != q.toLowerCase())].take(6).toList();
    ref.read(keyValueStoreProvider).setString(_recentKey, jsonEncode(list));
  }

  void _clearRecent() {
    ref.read(keyValueStoreProvider).remove(_recentKey);
    setState(() {});
  }

  @override
  void dispose() {
    _settle?.cancel();
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final typed = _q.text.trim();
    final res = ref.watch(medSearchProvider(_query));
    if (res.hasValue && !res.isLoading) _shown = res.value!;
    final r = _query.isEmpty ? const <Med>[] : (res.valueOrNull ?? _shown);
    // Skeletons only the first time; after that the old results stay until
    // the new ones arrive.
    final loading = _query.isNotEmpty && res.isLoading && !res.hasValue && _shown.isEmpty;
    final pending = typed.toLowerCase() != _query || (res.isLoading && !res.hasValue);
    final recent = _recent;
    return NScreen(
      bottom: SearchHeader(controller: _q, hint: 'Search medicines', onChanged: _typed, autofocus: widget.initial.isEmpty),
      slivers: [
          box(const T('Medicines', size: 28, w: 800, ls: -0.025), t: 22),
        if (_query.isNotEmpty && !pending) box(T('${r.length} result${r.length == 1 ? '' : 's'} for “$typed”', size: 13, w: 700, color: kSub), t: 10),
        if (typed.isEmpty && recent.isNotEmpty)
          box(
            VStack(gap: 12, [
              Row(children: [
                const Expanded(child: T('Recent', size: 13, w: 700, color: kSub)),
                Tap(onTap: _clearRecent, child: const T('Clear', size: 13, w: 700, color: kSapphire)),
              ]),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in recent) Choice(s, selected: false, onTap: () => _search(s)),
              ]),
            ]),
            t: 10,
          ),
        if (typed.isEmpty) ...[
          if (recent.isNotEmpty) box(Container(height: 1, color: kLine), t: 18),
          box(
            VStack(gap: 12, [
              const T('Popular searches', size: 13, w: 700, color: kSub),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in const ['Paracetamol', 'Telmisartan', 'Metformin', 'Vitamin D3', 'Cetirizine', 'Pantoprazole'])
                  Choice(s, selected: false, onTap: () => _search(s.toLowerCase())),
              ]),
            ]),
            t: recent.isEmpty ? 10 : 18,
          ),
        ],
        if (loading && typed.isNotEmpty)
          for (var i = 0; i < 3; i++) box(const SkeletonCard(), t: 12)
        else if (typed.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            sliver: SliverList.separated(
              itemCount: r.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (c, i) => FadeIn(key: ValueKey(r[i].name), delay: Duration(milliseconds: 30 * i), child: _row(c, r[i], typed)),
            ),
          ),
        if (typed.isNotEmpty && r.isEmpty && !pending && res.hasError)
          box(SwaraEmpty('Couldn’t search right now', body: 'Check your connection and try again.'))
        else if (typed.isNotEmpty && r.isEmpty && !pending)
          box(
            const SwaraEmpty('No medicines found', body: 'Try the salt name, or upload a prescription.'),
          ),
      ],
    );
  }

  /// The name with the letters that matched in bold, as iOS search does.
  Widget _name(String name, String q) {
    final i = q.isEmpty ? -1 : name.toLowerCase().indexOf(q.toLowerCase());
    if (i < 0) return T(name, size: 15, w: 700);
    final base = ts(size: 15, w: 600, color: kBody);
    final hit = ts(size: 15, w: 800);
    return Text.rich(
      TextSpan(style: base, children: [
        TextSpan(text: name.substring(0, i)),
        TextSpan(text: name.substring(i, i + q.length), style: hit),
        TextSpan(text: name.substring(i + q.length)),
      ]),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _row(BuildContext context, Med m, String q) => Tap(
        scale: 0.98,
        onTap: () {
          _remember();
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
                _name(m.name, q),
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
