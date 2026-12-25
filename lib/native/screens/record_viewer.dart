import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../../core/data/api_exception.dart';
import '../../core/live_config.dart';
import '../../core/providers.dart';
import '../data/family.dart';
import '../data/lab_results.dart';
import '../data/records.dart';
import '../data/session.dart';
import '../kit/actions.dart';
import '../kit/gestures.dart' show SkeletonCard;
import '../kit/kit.dart';
import '../kit/scenes.dart' show SwaraEmpty;
import '../nav.dart';
import '../share/share_files.dart';

/// One page of a record: a short-lived link to the file.
class RecordPage {
  const RecordPage(this.url);
  final String url;

  /// PDFs open in the system viewer; pictures show here.
  bool get pdf => Uri.tryParse(url)?.path.toLowerCase().endsWith('.pdf') ?? false;
}

/// The pages of a record. An order's prescription has its pages on the order;
/// anything else has one file on the record.
final recordPagesProvider = FutureProvider.autoDispose.family<List<RecordPage>, String>((ref, id) async {
  final api = ref.watch(apiClientProvider);
  final rec = viewedRecord;
  if (rec != null && rec.id == id && rec.orderId != null) {
    final r = await api.getMap('/orders/${rec.orderId}/prescription-files');
    return [
      for (final f in (r['files'] as List? ?? const []))
        if (f is Map && '${f['url'] ?? ''}'.isNotEmpty) RecordPage('${f['url']}'),
    ];
  }
  final r = await api.getMap('/records/$id/files');
  // A record can have several pages (a lab report saved at once).
  final files = r['files'];
  if (files is List && files.isNotEmpty) {
    return [
      for (final f in files)
        if (f is Map && '${f['url'] ?? ''}'.isNotEmpty) RecordPage('${f['url']}'),
    ];
  }
  final url = '${r['url'] ?? ''}';
  return url.isEmpty ? const [] : [RecordPage(url)];
});

/// Shares a record's real file(s) through the share sheet.
Future<void> shareRecord(BuildContext context, WidgetRef ref, HealthRecord rec) async {
  viewedRecord = rec;
  try {
    final pages = await ref.read(recordPagesProvider(rec.id).future);
    final files = <ShareFile>[];
    for (var i = 0; i < pages.length; i++) {
      final res = await http.get(Uri.parse(pages[i].url)).timeout(const Duration(seconds: 60));
      if (res.statusCode >= 300) continue;
      final ext = pages[i].pdf ? 'pdf' : 'jpg';
      final base = '${rec.title}${pages.length > 1 ? ' ${i + 1}' : ''}'.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
      final name = '${base.isEmpty ? 'record' : base}.$ext';
      files.add(ShareFile(name, res.bodyBytes, mime: pages[i].pdf ? 'application/pdf' : 'image/jpeg'));
    }
    if (!context.mounted) return;
    if (files.isEmpty) return toast(context, 'Couldn’t load the file');
    await shareWithFiles(context, text: rec.title, files: files);
  } catch (e) {
    if (context.mounted) toast(context, friendlyError(e));
  }
}

/// A saved prescription or document, showing the real file from the server.
class RecordViewerScreen extends ConsumerWidget {
  const RecordViewerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rec = viewedRecord;
    if (rec == null) {
      return NScreen(
        headerHeight: 84,
        header: const TopBar(title: 'Document', titleSize: 19),
        slivers: [box(const SwaraEmpty('Nothing to show', body: 'Open a document from Records.'), t: 20)],
      );
    }
    final pages = ref.watch(recordPagesProvider(rec.id));
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    final who = family.where((m) => m.id == rec.memberId).firstOrNull;
    final sub = [if (who != null) memberName({'relation': who.relation, 'name': who.name}), DateFormat('d MMM yyyy').format(rec.date)].join(' · ');
    final isRx = rec.kind == RecordKind.prescription;
    // A lab report: its analysis, or another try at reading it.
    final insights = rec.kind == RecordKind.report && featureOn(ref, Feature.healthInsights) && !ref.watch(sampleModeProvider);
    final seeAnalysis = insights && rec.hasResults;
    final readAgain = insights && !rec.hasResults && rec.canReadAgain;
    final note = !insights || rec.hasResults
        ? null
        : switch (rec.analysisStatus) {
            'pending' => 'Reading this report. The results will show here when they’re ready.',
            'unclear' => 'We couldn’t read this report clearly. A sharper photo of each page usually helps.',
            'not_lab_report' => 'This doesn’t look like a lab report, so it’s kept as it is.',
            'failed' => 'We couldn’t read this report. You can try again.',
            _ => null,
          };

    return NScreen(
      headerHeight: 84,
      header: TopBar(title: isRx ? 'Prescription' : 'Document', titleSize: 19, sub: sub),
      onRefresh: () async {
        ref.invalidate(recordPagesProvider(rec.id));
        await ref.read(recordPagesProvider(rec.id).future).catchError((_) => const <RecordPage>[]);
      },
      bottom: SheetBar(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (seeAnalysis || readAgain) ...[
          seeAnalysis
              ? PrimaryButton('See analysis', onTap: () {
                  analysisMemberId = rec.memberId;
                  go(context, 'Analysis');
                })
              : PrimaryButton('Try reading again', onTap: () {
                  analysisMemberId = rec.memberId;
                  analysingRecordIds = [rec.id];
                  analysingTitle = rec.title;
                  analysingWho = who == null ? '' : memberName({'relation': who.relation, 'name': who.name});
                  analysingForce = true;
                  go(context, 'Analysing');
                }),
          const SizedBox(height: 10),
        ],
        Row(children: [
          Expanded(
            child: SecondaryButton('Share', icon: const Sv('k060268', size: 17, color: kSapphire), onTap: () => shareRecord(context, ref, rec)),
          ),
          if (rec.orderId != null) ...[
            const SizedBox(width: 10),
            Expanded(
              child: SecondaryButton('View order', onTap: () {
                lastOrderId = rec.orderId;
                go(context, 'OrderDetail');
              }),
            ),
          ],
        ]),
        ]),
      ),
      slivers: [
        box(T(rec.title, size: 15, w: 700, color: kSub), t: 4),
        if (note != null)
          box(
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(16)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Sv('kaa64cf', size: 16, color: kSapphire),
                const SizedBox(width: 10),
                Expanded(child: T(note, size: 13, lh: 1.45, color: kInk2)),
              ]),
            ),
            t: 12,
          ),
        ...switch (pages) {
          AsyncData(:final value) when value.isEmpty => [box(const SwaraEmpty('No file', body: 'This document has no file to show.'), t: 16)],
          AsyncData(:final value) => [
              for (var i = 0; i < value.length; i++)
                box(_Page(value[i], index: i, count: value.length), t: i == 0 ? 14 : 12),
            ],
          AsyncError() => [
              box(
                VStack(gap: 12, [
                  const SwaraEmpty('Couldn’t load the file', body: 'Check your connection and try again.'),
                  SecondaryButton('Try again', onTap: () => ref.invalidate(recordPagesProvider(rec.id))),
                ]),
                t: 16,
              ),
            ],
          _ => [box(const SkeletonCard(lines: 6), t: 14)],
        },
      ],
    );
  }
}

/// One page: the picture (tap to zoom) or a button for a PDF.
class _Page extends StatelessWidget {
  const _Page(this.page, {required this.index, required this.count});
  final RecordPage page;
  final int index;
  final int count;

  void _zoom(BuildContext context) {
    HapticFeedback.lightImpact();
    Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0xF20E0E10),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (c, _, __) => GestureDetector(
        onTap: () => Navigator.of(c).pop(),
        child: SafeArea(
          child: InteractiveViewer(
            minScale: 1,
            maxScale: 5,
            child: Center(child: Image.network(page.url, fit: BoxFit.contain)),
          ),
        ),
      ),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final label = count > 1 ? 'Page ${index + 1} of $count' : null; // i18n: keep (numbers)
    if (page.pdf) {
      return Card2(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          const IconTile('kdcb30b', size: 44, tone: Tone.blue, radius: 12),
          const SizedBox(width: 12),
          Expanded(child: T(label ?? 'PDF document', size: 15, w: 700)),
          LinkButton('Open', size: 15, onTap: () => openUrl(page.url)),
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (label != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: T(label, size: 13, w: 700, color: kSub)),
      Tap(
        scale: 0.99,
        onTap: () => _zoom(context),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            color: Colors.white,
            constraints: const BoxConstraints(minHeight: 220),
            child: Image.network(
              page.url,
              fit: BoxFit.fitWidth,
              loadingBuilder: (_, child, p) => p == null ? child : const SizedBox(height: 320, child: Center(child: CircularProgressIndicator.adaptive())),
              errorBuilder: (_, __, ___) => const SizedBox(
                height: 200,
                child: Center(child: T('Couldn’t show this page', size: 14, color: kSub)),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
