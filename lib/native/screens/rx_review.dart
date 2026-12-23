import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/device/scanner.dart';
import '../../core/data/api_exception.dart';
import '../../core/device/media.dart';
import '../../core/providers.dart';
import '../data/addresses.dart';
import '../data/family.dart';
import '../data/order.dart' show cartProvider;
import '../data/rx_draft.dart';
import '../data/rx_read.dart';
import '../kit/kit.dart';
import '../kit/rx_paper.dart';
import '../nav.dart';
import 'rx_camera.dart';

class RxReviewScreen extends ConsumerStatefulWidget {
  const RxReviewScreen({super.key});

  @override
  ConsumerState<RxReviewScreen> createState() => _RxReviewScreenState();
}

class _RxReviewScreenState extends ConsumerState<RxReviewScreen> {
  int? _who; // family member id
  int _mode = 0;
  int? _addressId;
  bool _sending = false;

  List<PickedPage> get _picked => ref.read(rxDraftProvider);

  /// Opened without picking anything (a saved prescription, or a preview):
  /// with sample data a sample page stands in.
  bool get _sample => _picked.isEmpty && ref.read(appConfigProvider).useSampleData;
  int get _pages => _sample ? 1 : _picked.length;

  Future<void> _delete(int i) async {
    final ok = await confirm(context, 'Remove page ${i + 1}?', 'You can add it again with the camera.', ok: 'Remove', destructive: true);
    if (!ok || !mounted) return;
    if (_picked.isNotEmpty) ref.read(rxDraftProvider.notifier).removeAt(i);
    if (ref.read(rxDraftProvider).isEmpty) back(context);
  }

  Future<void> _addPage() async {
    final src = await askPageSource(context);
    if (src == null || !mounted) return;
    if (src == PageSource.camera) {
      final scanned = await scanDocuments(max: RxDraft.maxPages - ref.read(rxDraftProvider).length);
      if (!mounted) return;
      if (scanned != null) {
        if (scanned.isNotEmpty) ref.read(rxDraftProvider.notifier).add(scanned);
        setState(() {});
        return;
      }
      await Navigator.of(context).push<bool>(CupertinoPageRoute(fullscreenDialog: true, builder: (_) => const RxCameraScreen(addPage: true)));
      if (mounted) setState(() {});
      return;
    }
    await addPages(context, ref, src);
  }

  /// "Let me choose medicines": the medicines the pharmacy stocks go in the
  /// cart; the rest the pharmacy finds from the prescription.
  Future<void> _choose(RxRead read) async {
    setState(() => _sending = true);
    HapticFeedback.mediumImpact();
    try {
      if (!ref.read(sampleModeProvider)) {
        final api = ref.read(apiClientProvider);
        for (final m in read.matched) {
          final q = m.quantity ?? 1;
          await api.send('PUT', '/cart/items/${m.match!.medicineId}', body: {'qty': q < 1 ? 1 : q});
        }
        ref.invalidate(cartProvider);
      }
      if (mounted) {
        setState(() => _sending = false);
        go(context, 'RxCart');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        toast(context, friendlyError(e));
      }
    }
  }

  Future<void> _send(List<Member> family, List<Address> addresses) async {
    final read = ref.read(rxScanProvider).read;
    if (_mode == 1 && read != null && read.done && read.matched.isNotEmpty) return _choose(read);
    final who = _who ?? family.firstOrNull?.id;
    if (who == null) return;
    setState(() => _sending = true);
    HapticFeedback.mediumImpact();
    try {
      await sendPrescription(ref,
          memberId: who, addressId: _addressId ?? _defaultAddress(addresses)?.id);
      if (mounted) go(context, 'RxVerify');
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        toast(context, friendlyError(e));
      }
    }
  }

  Address? _defaultAddress(List<Address> list) => list.where((a) => a.isDefault).firstOrNull ?? list.firstOrNull;

  Future<void> _pickAddress(List<Address> list) async {
    final labels = [for (final a in list) '${a.title} · ${a.line}'];
    final cur = list.where((a) => a.id == _addressId).firstOrNull ?? _defaultAddress(list);
    final v =
        await pickOne(context, 'Deliver to', [...labels, 'Add a new address'], current: cur == null ? null : '${cur.title} · ${cur.line}');
    if (v == null || !mounted) return;
    if (v == 'Add a new address') {
      go(context, 'Addresses');
      return;
    }
    setState(() => _addressId = list[labels.indexOf(v)].id);
  }

  /// Retake: back to the upload screen with nothing picked.
  void _retake() {
    ref.read(rxDraftProvider.notifier).clear();
    back(context);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(rxDraftProvider);
    final scan = ref.watch(rxScanProvider);
    if (!scan.reading && scan.read == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(rxScanProvider.notifier).start();
      });
    }
    final read = scan.read;
    final done = read != null && read.done;
    // Ordering everything is offered only when the medicines were read.
    final canChoose = read != null && read.done && read.matched.isNotEmpty;
    if (!done || (_mode == 1 && !canChoose)) _mode = 0;
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    final addresses = ref.watch(addressesProvider).valueOrNull ?? const <Address>[];
    final people = [...family.where((m) => m.isSelf), ...family.where((m) => !m.isSelf)];
    _who ??= people.firstOrNull?.id; // you, unless you pick someone else
    final addr = addresses.where((a) => a.id == _addressId).firstOrNull ?? _defaultAddress(addresses);
    return NScreen(
      headerHeight: 84,
      header: TopBar(title: 'Review and send', titleSize: 19, sub: '$_pages ${_pages == 1 ? 'page' : 'pages'} added'),
      bottom: BottomBar(
        child: PrimaryButton(
          _mode == 1 ? 'Choose medicines' : 'Send for verification',
          trailingArrow: true,
          enabled: _pages > 0 && people.isNotEmpty && !scan.reading,
          loading: _sending,
          onTap: () => _send(family, addresses),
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
                  if (_pages < RxDraft.maxPages)
                    Tap(
                      scale: 0.95,
                      onTap: _addPage,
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
            _readNote(scan),
            VStack(gap: 12, [
              const T('Who is this for?', size: 17, w: 800),
              HStack(gap: 10, [
                for (final m in people.take(3)) Expanded(child: _person(m)),
              ]),
            ]),
            if (done)
              VStack(gap: 12, [
                const T('What should we do next?', size: 17, w: 800),
                _option(0, 'k4e802e', 'Order everything prescribed', 'The full course, in the quantities your doctor wrote', tag: 'FASTEST'),
                if (canChoose) _option(1, 'k5f96a8', 'Let me choose medicines', 'Pick medicines and quantities in your cart'),
              ]),
            Tap(
              scale: 0.98,
              onTap: () => _pickAddress(addresses),
              child: Card2(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: HStack(gap: 12, [
                  IconTile('kaa5704'),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T(addr == null ? 'Deliver to' : 'Deliver to ${addr.title}', size: 13, color: kSub),
                      T(addr?.line ?? 'Add an address', size: 15, w: 700, maxLines: 1, ellipsis: true),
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

  /// What was read from the prescription, claiming only what the server
  /// found.
  Widget _readNote(RxScan scan) {
    final read = scan.read;
    Widget note(Color bg, Widget icon, List<Widget> body) => Container(
          key: const ValueKey('rx-read-note'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            icon,
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: body)),
          ]),
        );
    if (read == null) {
      return note(kBlueTint, const Padding(padding: EdgeInsets.only(top: 1), child: CupertinoActivityIndicator(radius: 9)), const [
        T('Reading your prescription…', size: 14, w: 700),
        T('This takes a few seconds', size: 13, color: kSub),
      ]);
    }
    switch (read.status) {
      case 'done' when read.done:
        final n = read.medicines.length;
        final facts = [
          if (read.doctorName.isNotEmpty) read.doctorName,
          if (read.date != null) DateFormat('dd MMM yyyy').format(read.date!),
          n == 1 ? '1 medicine' : '$n medicines',
        ].join(' · ');
        return note(kGreenTint, const Sv('k7be1dd', size: 20, color: kGreen), [
          const T('Looks clear', size: 14, w: 700, color: kGreen),
          T(facts, size: 14, color: const Color(0xFF2F5C45)),
          const SizedBox(height: 8),
          for (final m in read.medicines)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const T('•  ', size: 13, color: Color(0xFF2F5C45)),
                Expanded(
                  child: T(m.how.isEmpty ? m.label : '${m.label} · ${m.how}', size: 13, color: const Color(0xFF2F5C45), maxLines: 2, ellipsis: true),
                ),
              ]),
            ),
        ]);
      case 'unclear':
        return note(kAmberSoft, const Sv('k9839a0', size: 20, color: kAmber), const [
          T('We couldn’t read it clearly', size: 14, w: 700, color: kAmber),
          T('The pharmacist will read it and send you a quote.', size: 13, color: kInk2),
        ]);
      case 'not_prescription':
        return note(kAmberSoft, const Sv('k9839a0', size: 20, color: kAmber), [
          const T('This doesn’t look like a prescription', size: 14, w: 700, color: kAmber),
          const T('Retake the photo, or send it anyway and the pharmacist will check.', size: 13, color: kInk2),
          const SizedBox(height: 8),
          LinkButton('Retake', size: 14, onTap: _retake),
        ]);
      default:
        return note(kBlueTint, const Sv('ke276db', size: 20, color: kSub), const [
          T('The pharmacy will read your prescription and send a quote.', size: 14, color: kInk2),
        ]);
    }
  }

  Widget _page(int i) => Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: kFog, borderRadius: BorderRadius.circular(18)),
        child: Stack(children: [
          Tap(
            scale: 0.97,
            label: 'View page ${i + 1}',
            onTap: _sample ? null : () => showPages(context, i).then((_) => mounted ? setState(() {}) : null),
            child: Hero(
              tag: 'rx-page-$i',
              child: Container(
                width: 120,
                height: 160,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), boxShadow: [sh(0, 6, 16, kInk14)]),
                child: _sample ? const FittedBox(fit: BoxFit.fitWidth, alignment: Alignment.topCenter, child: RxPaper()) : _thumb(_picked[i]),
              ),
            ),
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
              label: 'Remove page ${i + 1}',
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

  Widget _thumb(PickedPage p) => p.isPdf
      ? Container(
          color: Colors.white,
          child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.picture_as_pdf_rounded, size: 34, color: kRed),
            SizedBox(height: 6),
            T('PDF', size: 13, w: 800, color: kSub),
          ]),
        )
      : Image.file(File(p.path), fit: BoxFit.cover, cacheWidth: 360);

  Widget _person(Member m) {
    final on = _who == m.id;
    final name = m.short;
    final initials = m.name.split(' ').where((e) => e.isNotEmpty).take(2).map((e) => e[0]).join().toUpperCase();
    return Tap(
      scale: 0.95,
      onTap: () => setState(() => _who = m.id),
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
