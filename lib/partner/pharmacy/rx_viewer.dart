import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  void _turn() => setState(() => _turns[_page] = ((_turns[_page] ?? 0) + 1) % 4);

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: kCamera,
        body: FutureBuilder<List<String>>(
          future: _pages,
          builder: (c, snap) {
            final urls = snap.data;
            final Widget body;
            if (snap.hasError) {
              body = Center(child: Padding(padding: const EdgeInsets.all(24), child: LoadError(snap.error, onRetry: () => setState(() => _pages = _fetch()))));
            } else if (urls == null) {
              body = const Center(child: CupertinoActivityIndicator(color: Colors.white));
            } else if (urls.isEmpty) {
              body = const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: T('No pages came with this order. Ask the customer to upload the prescription again.',
                      color: Colors.white, align: TextAlign.center, lh: 1.45),
                ),
              );
            } else {
              body = PageView.builder(
                itemCount: urls.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (_, i) => InteractiveViewer(
                  maxScale: 6,
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, top + 72, 16, bottom + 72),
                      child: RotatedBox(quarterTurns: _turns[i] ?? 0, child: _PageImage(url: urls[i])),
                    ),
                  ),
                ),
              );
            }
            return Stack(children: [
              Positioned.fill(child: body),
              // The customer's viewer header: round dark glass buttons over the page.
              Positioned(
                top: top + 8,
                left: 16,
                right: 16,
                child: Row(children: [
                  const BackSquare(dark: true),
                  const SizedBox(width: 12),
                  const Expanded(child: T('Prescription', size: 19, w: 800, color: Colors.white, ellipsis: true)),
                  if (urls != null && urls.isNotEmpty)
                    Tooltip(
                      message: tr('Turn page'),
                      child: Tap(
                        scale: 0.92,
                        label: 'Turn page',
                        onTap: _turn,
                        child: const LiquidGlass(
                          width: 44,
                          height: 44,
                          dark: true,
                          shape: BoxShape.circle,
                          child: Icon(Icons.rotate_right_rounded, size: 22, color: Colors.white),
                        ),
                      ),
                    ),
                ]),
              ),
              if (urls != null && urls.length > 1)
                Positioned(
                  bottom: bottom + 16,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: LiquidGlass(
                      height: 36,
                      dark: true,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Center(
                        widthFactor: 1,
                        child: T(tr('Page {0} of {1}').replaceAll('{0}', '${_page + 1}').replaceAll('{1}', '${urls.length}'),
                            size: 13, w: 700, color: Colors.white),
                      ),
                    ),
                  ),
                ),
            ]);
          },
        ),
      ),
    );
  }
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
