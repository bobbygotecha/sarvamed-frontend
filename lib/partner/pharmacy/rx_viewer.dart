import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../native/kit/actions.dart';
import '../../native/kit/kit.dart';
import 'pharmacy_data.dart';

/// The prescription's pages, one per swipe: pinch to zoom, turn a page that
/// was photographed sideways. PDFs open in the phone's viewer.
class RxViewer extends ConsumerStatefulWidget {
  const RxViewer({super.key, required this.orderId});
  final String orderId;

  @override
  ConsumerState<RxViewer> createState() => _RxViewerState();
}

class _RxViewerState extends ConsumerState<RxViewer> {
  late Future<List<String>> _pages = _fetch();

  Future<List<String>> _fetch() => ref.read(pharmacyRepoProvider).files(widget.orderId);
  final Map<int, int> _turns = {};
  int _page = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kCamera,
        appBar: AppBar(
          backgroundColor: kCamera,
          foregroundColor: Colors.white,
          title: const T('Prescription', size: 18, w: 800, color: Colors.white),
          actions: [
            IconButton(
              tooltip: tr('Turn page'),
              icon: const Icon(Icons.rotate_right_rounded),
              onPressed: () => setState(() => _turns[_page] = ((_turns[_page] ?? 0) + 1) % 4),
            ),
          ],
        ),
        body: FutureBuilder<List<String>>(
          future: _pages,
          builder: (c, snap) {
            if (snap.hasError) {
              return Center(child: Padding(padding: const EdgeInsets.all(24), child: LoadError(snap.error, onRetry: () => setState(() => _pages = _fetch()))));
            }
            final urls = snap.data;
            if (urls == null) return const Center(child: CupertinoActivityIndicator(color: Colors.white));
            if (urls.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: T('No pages came with this order. Ask the customer to upload the prescription again.',
                      color: Colors.white, align: TextAlign.center, lh: 1.45),
                ),
              );
            }
            return Column(children: [
              Expanded(
                child: PageView.builder(
                  itemCount: urls.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) => InteractiveViewer(
                    maxScale: 6,
                    child: Center(child: RotatedBox(quarterTurns: _turns[i] ?? 0, child: _PageImage(url: urls[i]))),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: T(tr('Page {0} of {1}').replaceAll('{0}', '${_page + 1}').replaceAll('{1}', '${urls.length}'), color: Colors.white),
              ),
            ]);
          },
        ),
      );
}

class _PageImage extends StatelessWidget {
  const _PageImage({required this.url});
  final String url;

  bool get _pdf => Uri.tryParse(url)?.path.toLowerCase().endsWith('.pdf') ?? false;

  @override
  Widget build(BuildContext context) {
    if (url.startsWith('sample://')) {
      // Sample data has no files: a plain page stands in.
      return Container(
        width: 300,
        height: 420,
        color: Colors.white,
        padding: const EdgeInsets.all(24),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          T('Sample prescription', size: 18, w: 800),
          SizedBox(height: 12),
          T('Rx', size: 28, w: 800, color: kSapphire),
        ]),
      );
    }
    if (_pdf) {
      return SecondaryButton('Open PDF', color: Colors.white, onTap: () => openUrl(url));
    }
    return Image.network(
      url,
      fit: BoxFit.contain,
      // The website: an <img> when the file store sends no CORS headers.
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      loadingBuilder: (_, child, p) => p == null ? child : const CupertinoActivityIndicator(color: Colors.white),
      errorBuilder: (_, __, ___) => Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.broken_image_outlined, color: Colors.white, size: 40),
        const SizedBox(height: 8),
        const T('This page could not be opened.', color: Colors.white),
        LinkButton('Open in the browser', color: Colors.white, onTap: () => openUrl(url)),
      ]),
    );
  }
}
