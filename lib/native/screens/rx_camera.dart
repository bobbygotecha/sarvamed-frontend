import 'dart:io';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/device/media.dart';
import '../../core/device/sounds.dart';
import '../data/rx_draft.dart';
import '../kit/actions.dart';
import '../kit/kit.dart';
import '../kit/rx_paper.dart';
import '../nav.dart';

const _mint = Color(0xFF7FE0B4);

/// SarvaMed's own camera for prescriptions: the live camera in our colours,
/// a page frame to line the paper up with, tap to focus, pinch to zoom,
/// flash, several pages in a row and the photo library one tap away.
///
/// Where there's no camera (the simulator, tests) it shows the sample
/// prescription instead, so the flow still works.
class RxCameraScreen extends ConsumerStatefulWidget {
  const RxCameraScreen({super.key, this.addPage = false});

  /// Opened from Review to add a page: the shot returns there.
  final bool addPage;

  @override
  ConsumerState<RxCameraScreen> createState() => _RxCameraScreenState();
}

enum _State { starting, live, denied, none }

class _RxCameraScreenState extends ConsumerState<RxCameraScreen> with TickerProviderStateMixin, WidgetsBindingObserver {
  CameraController? _c;
  _State _state = _State.starting;
  FlashMode _flash = FlashMode.off;
  double _zoom = 1, _minZoom = 1, _maxZoom = 1, _baseZoom = 1;
  Offset? _focus;
  bool _busy = false;
  bool _flashOverlay = false;

  late final AnimationController _scan = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  late final AnimationController _focusAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!motionOff) _scan.repeat(reverse: true);
    if (widget.addPage == false) {
      // A fresh scan starts a fresh prescription.
      Future.microtask(() => ref.read(rxDraftProvider.notifier).clear());
    }
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scan.dispose();
    _focusAnim.dispose();
    _c?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    final c = _c;
    if (s == AppLifecycleState.inactive && c != null && c.value.isInitialized) {
      _c = null;
      c.dispose();
      if (mounted) setState(() => _state = _State.starting);
    } else if (s == AppLifecycleState.resumed && _c == null && _state != _State.none) {
      _start();
    }
  }

  Future<void> _start() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) {
      setState(() => _state = _State.none);
      return;
    }
    try {
      final cams = await availableCameras();
      final back = cams.where((c) => c.lensDirection == CameraLensDirection.back).firstOrNull ?? cams.firstOrNull;
      if (back == null) {
        if (mounted) setState(() => _state = _State.none);
        return;
      }
      final c = CameraController(back, ResolutionPreset.veryHigh, enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);
      await c.initialize();
      await c.setFlashMode(_flash);
      try {
        await c.setFocusMode(FocusMode.auto);
      } catch (_) {}
      _minZoom = await c.getMinZoomLevel();
      _maxZoom = (await c.getMaxZoomLevel()).clamp(1, 8).toDouble();
      _zoom = _minZoom;
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _c = c;
        _state = _State.live;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() => _state = e.code.contains('Denied') || e.code.contains('Restricted') ? _State.denied : _State.none);
    } catch (_) {
      if (mounted) setState(() => _state = _State.none);
    }
  }

  Future<void> _cycleFlash() async {
    HapticFeedback.selectionClick();
    final next = switch (_flash) { FlashMode.off => FlashMode.auto, FlashMode.auto => FlashMode.always, _ => FlashMode.off };
    setState(() => _flash = next);
    try {
      await _c?.setFlashMode(next);
    } catch (_) {}
  }

  Future<void> _focusAt(Offset local, Size size) async {
    final c = _c;
    if (c == null) return;
    HapticFeedback.selectionClick();
    setState(() => _focus = local);
    _focusAnim.forward(from: 0);
    final p = Offset((local.dx / size.width).clamp(0, 1), (local.dy / size.height).clamp(0, 1));
    try {
      await c.setFocusPoint(p);
      await c.setExposurePoint(p);
    } catch (_) {}
  }

  Future<void> _take() async {
    if (_busy) return;
    final pages = ref.read(rxDraftProvider);
    if (pages.length >= RxDraft.maxPages) return _done();
    setState(() {
      _busy = true;
      _flashOverlay = true;
    });
    HapticFeedback.heavyImpact();
    Sounds.success();
    Future.delayed(const Duration(milliseconds: 140), () {
      if (mounted) setState(() => _flashOverlay = false);
    });
    try {
      final c = _c;
      if (c != null) {
        final x = await c.takePicture();
        ref.read(rxDraftProvider.notifier).add([PickedPage(path: x.path, mime: 'image/jpeg', size: await x.length())]);
      }
      if (!mounted) return;
      // From Review, or with the sample camera, one page is the whole job.
      if (widget.addPage || c == null || ref.read(rxDraftProvider).length >= RxDraft.maxPages) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        if (mounted) _done();
      }
    } catch (_) {
      if (mounted) toast(context, 'Couldn’t take the photo. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _done() {
    if (widget.addPage) {
      Navigator.of(context).pop(true);
    } else {
      go(context, 'RxReview');
    }
  }

  Future<void> _gallery() async {
    final added = await addPages(context, ref, PageSource.gallery);
    if (added && mounted) _done();
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final pages = ref.watch(rxDraftProvider);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: kCamera,
        body: LayoutBuilder(builder: (context, box) {
          final size = box.biggest;
          // The page frame: A4-ish, centred a little above the middle.
          final fw = (size.width - 56).clamp(200.0, 340.0);
          final fh = fw * 1.32;
          final frame = Rect.fromCenter(center: Offset(size.width / 2, pad.top + 74 + fh / 2 + 24), width: fw, height: fh);
          return Stack(children: [
            Positioned.fill(child: _viewfinder(size)),
            // Darken outside the frame so the page stands out.
            if (_state == _State.live)
              Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Mask(frame)))),
            Positioned.fromRect(rect: frame, child: IgnorePointer(child: _frameDecor(frame.size))),
            if (_focus != null)
              Positioned(
                left: _focus!.dx - 34,
                top: _focus!.dy - 34,
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _focusAnim,
                    builder: (_, __) {
                      final t = Curves.easeOutBack.transform(_focusAnim.value.clamp(0, 1));
                      return Opacity(
                        opacity: (1.6 - _focusAnim.value).clamp(0, 1),
                        child: Transform.scale(
                          scale: 1.4 - 0.4 * t,
                          child: Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: _mint, width: 2)),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            // top bar
            Positioned(
              top: pad.top + 10,
              left: 16,
              right: 16,
              child: Row(children: [
                _glass(onTap: () => back(context), label: 'Close', child: const Icon(CupertinoIcons.xmark, size: 18, color: Colors.white)),
                const Expanded(
                  child: Column(children: [
                    T('Scan prescription', size: 16, w: 800, color: Colors.white),
                    T('Up to 3 pages', size: 12, color: kWhite70),
                  ]),
                ),
                _glass(
                  onTap: _state == _State.live ? _cycleFlash : null,
                  label: 'Flash ${_flash.name}',
                  on: _flash != FlashMode.off,
                  child: Icon(_flash == FlashMode.off ? CupertinoIcons.bolt_slash_fill : CupertinoIcons.bolt_fill,
                      size: 18, color: _flash != FlashMode.off ? Colors.black : Colors.white),
                  badge: _flash == FlashMode.auto ? 'A' : null,
                ),
              ]),
            ),
            // hint
            Positioned(
              top: frame.top - 46,
              left: 0,
              right: 0,
              child: Center(child: _hint()),
            ),
            if (_state == _State.live && _maxZoom > _minZoom + 0.1)
              Positioned(
                top: frame.bottom + 12,
                left: 0,
                right: 0,
                child: Center(
                  child: Tap(
                    scale: 0.92,
                    onTap: () async {
                      final z = _zoom < 1.9 ? 2.0.clamp(_minZoom, _maxZoom).toDouble() : _minZoom;
                      setState(() => _zoom = z);
                      try {
                        await _c?.setZoomLevel(z);
                      } catch (_) {}
                    },
                    child: Container(
                      height: 30,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(color: const Color(0x66000000), borderRadius: BorderRadius.circular(999)),
                      child: Center(child: T('${_zoom.toStringAsFixed(_zoom % 1 == 0 ? 0 : 1)}×', size: 13, w: 800, color: _mint)),
                    ),
                  ),
                ),
              ),
            // bottom panel
            Positioned(left: 0, right: 0, bottom: 0, child: _bottom(pad, pages)),
            if (_state == _State.denied) Positioned.fill(child: _denied(pad)),
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: _flashOverlay ? 0.85 : 0,
                duration: const Duration(milliseconds: 90),
                child: const ColoredBox(color: Colors.white, child: SizedBox.expand()),
              ),
            ),
          ]);
        }),
      ),
    );
  }

  Widget _viewfinder(Size size) {
    final c = _c;
    if (_state == _State.live && c != null && c.value.isInitialized) {
      final ar = c.value.aspectRatio; // landscape ratio from the sensor
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => _focusAt(d.localPosition, size),
        onScaleStart: (_) => _baseZoom = _zoom,
        onScaleUpdate: (d) async {
          if (d.pointerCount < 2) return;
          final z = (_baseZoom * d.scale).clamp(_minZoom, _maxZoom).toDouble();
          if ((z - _zoom).abs() < 0.02) return;
          setState(() => _zoom = z);
          try {
            await c.setZoomLevel(z);
          } catch (_) {}
        },
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(width: size.width, height: size.width * ar, child: CameraPreview(c)),
            ),
          ),
        ),
      );
    }
    if (_state == _State.starting) {
      return const ColoredBox(color: kCamera, child: Center(child: CupertinoActivityIndicator(color: Colors.white)));
    }
    // No camera here. Live: only the dark viewfinder (pick from Photos or
    // Files instead). Sample: the sample prescription on a dark desk.
    if (!ref.watch(sampleModeProvider)) {
      return const ColoredBox(color: kCamera, child: Center(child: Icon(CupertinoIcons.camera, size: 44, color: kWhite30)));
    }
    return Stack(children: [
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.1),
              radius: 0.9,
              colors: [Color(0xFF3A3A3C), Color(0xFF1C1C1E), kCamera],
              stops: [0, 0.7, 1],
            ),
          ),
        ),
      ),
      Positioned(
        top: MediaQuery.paddingOf(context).top + 104,
        left: 0,
        right: 0,
        child: Center(
          child: Transform.rotate(
            angle: -2.5 * 3.14159 / 180,
            child: Container(
              decoration: BoxDecoration(boxShadow: [sh(0, 30, 60, kBlack50)]),
              child: const SizedBox(width: 262, height: 350, child: FittedBox(child: RxPaper())),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _frameDecor(Size s) => Stack(children: [
        // corners
        for (final a in const [Alignment.topLeft, Alignment.topRight, Alignment.bottomLeft, Alignment.bottomRight])
          Align(alignment: a, child: SizedBox(width: 34, height: 34, child: CustomPaint(painter: _Corner(a)))),
        // scanning line
        AnimatedBuilder(
          animation: _scan,
          builder: (_, __) => Positioned(
            left: 14,
            right: 14,
            top: 14 + (s.height - 30) * Curves.easeInOut.transform(_scan.value),
            child: Container(
              height: 2,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0x007FE0B4), _mint, Color(0x007FE0B4)]),
                boxShadow: [sh(0, 0, 12, const Color(0x997FE0B4))],
              ),
            ),
          ),
        ),
      ]);

  Widget _hint() => ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: const Color(0x8C1E6B45), borderRadius: BorderRadius.circular(999)),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(CupertinoIcons.viewfinder, size: 15, color: Colors.white),
              SizedBox(width: 8),
              T('Fit the whole page inside the frame', size: 13, w: 700, color: Colors.white),
            ]),
          ),
        ),
      );

  Widget _bottom(EdgeInsets pad, List<PickedPage> pages) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            padding: EdgeInsets.fromLTRB(24, 16, 24, pad.bottom > 0 ? pad.bottom + 6 : 24),
            decoration: const BoxDecoration(
              color: Color(0xB3101B2C),
              border: Border(top: BorderSide(color: Color(0x1FFFFFFF))),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < RxDraft.maxPages; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: i < pages.length ? 22 : 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(color: i < pages.length ? _mint : kWhite20, borderRadius: BorderRadius.circular(4)),
                  ),
                const SizedBox(width: 10),
                T(pages.isEmpty ? 'Page 1' : '${pages.length} of ${RxDraft.maxPages} pages', size: 12.5, w: 700, color: kWhite70),
              ]),
              const SizedBox(height: 16),
              Row(children: [
                // last page taken (tap to look at it), or the photo library
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: pages.isEmpty
                        ? _glass(
                            size: 52,
                            label: 'Choose from photos',
                            onTap: _gallery,
                            child: const Icon(CupertinoIcons.photo_on_rectangle, size: 22, color: Colors.white))
                        : Tap(
                            scale: 0.92,
                            label: 'View ${pages.length} pages',
                            onTap: () => showPages(context, pages.length - 1),
                            child: Stack(clipBehavior: Clip.none, children: [
                              Hero(
                                tag: 'rx-page-${pages.length - 1}',
                                child: Container(
                                  width: 52,
                                  height: 52,
                                  clipBehavior: Clip.antiAlias,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: Colors.white, width: 2),
                                    color: kPaperWarm,
                                  ),
                                  child: _pageImage(pages.last, thumb: true),
                                ),
                              ),
                              Positioned(
                                right: -6,
                                top: -6,
                                child: Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(color: _mint, shape: BoxShape.circle, border: Border.all(color: kNavy, width: 2)),
                                  child: Center(child: T('${pages.length}', size: 10.5, w: 800, color: kNavy)),
                                ),
                              ),
                            ]),
                          ),
                  ),
                ),
                // shutter
                Tap(
                  scale: 0.88,
                  haptic: false,
                  label: 'Take photo',
                  onTap: _state == _State.denied ? null : _take,
                  child: Container(
                    width: 80,
                    height: 80,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _busy ? _mint : Colors.white,
                      ),
                      child: _busy ? const Center(child: CupertinoActivityIndicator(color: kNavy)) : null,
                    ),
                  ),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      transitionBuilder: (c, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: c)),
                      child: pages.isEmpty
                          ? const SizedBox(width: 52, key: ValueKey('none'))
                          : Tap(
                              key: const ValueKey('done'),
                              scale: 0.92,
                              label: 'Done',
                              onTap: _done,
                              child: Container(
                                height: 44,
                                constraints: const BoxConstraints(minWidth: 76),
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                decoration: BoxDecoration(color: _mint, borderRadius: BorderRadius.circular(999)),
                                child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                                  const Flexible(child: T('Done', size: 15, w: 800, color: kNavy, maxLines: 1, ellipsis: true)),
                                  const SizedBox(width: 4),
                                  const Icon(CupertinoIcons.chevron_right, size: 14, color: kNavy),
                                ]),
                              ),
                            ),
                    ),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      );

  Widget _denied(EdgeInsets pad) => ColoredBox(
        color: const Color(0xF20E0E10),
        child: Padding(
          padding: EdgeInsets.fromLTRB(32, pad.top + 80, 32, pad.bottom + 40),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(color: Color(0x1F7FE0B4), shape: BoxShape.circle),
              child: const Icon(CupertinoIcons.camera_fill, size: 32, color: _mint),
            ),
            const SizedBox(height: 18),
            const T('Allow the camera to scan', size: 21, w: 800, color: Colors.white, align: TextAlign.center),
            const SizedBox(height: 8),
            const T('SarvaMed only uses the camera when you scan a prescription or report. Turn it on in Settings.',
                size: 15, lh: 1.45, color: kWhite70, align: TextAlign.center),
            const SizedBox(height: 24),
            PrimaryButton('Open Settings', onTap: () => openUrl('app-settings:')),
            const SizedBox(height: 12),
            Tap(
              onTap: _gallery,
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: T('Choose from photos instead', size: 15, w: 700, color: _mint),
              ),
            ),
            const SizedBox(height: 4),
            Tap(onTap: () => back(context), child: const Padding(padding: EdgeInsets.all(10), child: T('Not now', size: 15, color: kWhite70))),
          ]),
        ),
      );

  Widget _glass({required Widget child, VoidCallback? onTap, String? label, bool on = false, double size = 44, String? badge}) => Tap(
        scale: 0.9,
        label: label,
        onTap: onTap,
        child: Stack(clipBehavior: Clip.none, children: [
          ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? const Color(0xFFFFD60A) : const Color(0x33FFFFFF),
                  border: Border.all(color: const Color(0x33FFFFFF)),
                ),
                child: Center(child: child),
              ),
            ),
          ),
          if (badge != null)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 16,
                height: 16,
                decoration: const BoxDecoration(color: Colors.black, shape: BoxShape.circle),
                child: Center(child: T(badge, size: 9, w: 800, color: Color(0xFFFFD60A))),
              ),
            ),
        ]),
      );
}

/// Darkens everything but the page frame.
class _Mask extends CustomPainter {
  _Mask(this.frame);
  final Rect frame;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(frame, const Radius.circular(18)))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(p, Paint()..color = const Color(0x73000000));
  }

  @override
  bool shouldRepaint(_Mask old) => old.frame != frame;
}

/// One rounded corner of the frame.
class _Corner extends CustomPainter {
  _Corner(this.a);
  final Alignment a;

  @override
  void paint(Canvas canvas, Size s) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.translate(s.width / 2, s.height / 2);
    canvas.scale(a.x < 0 ? 1 : -1, a.y < 0 ? 1 : -1);
    canvas.translate(-s.width / 2, -s.height / 2);
    const r = 16.0;
    final path = Path()
      ..moveTo(2, s.height - 4)
      ..lineTo(2, r + 2)
      ..arcToPoint(const Offset(r + 2, 2), radius: const Radius.circular(r))
      ..lineTo(s.width - 4, 2);
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Corner old) => old.a != a;
}

Widget _pageImage(PickedPage p, {bool thumb = false}) => p.isPdf
    ? Center(child: Icon(CupertinoIcons.doc_fill, color: kSapphire, size: thumb ? 24 : 64))
    : Image.file(File(p.path),
        fit: thumb ? BoxFit.cover : BoxFit.contain,
        cacheWidth: thumb ? 160 : null,
        errorBuilder: (_, __, ___) => const FittedBox(fit: BoxFit.contain, child: RxPaper()));

/// Opens the pages taken so far, at [index]: swipe between them, zoom in,
/// retake or delete one.
Future<void> showPages(BuildContext context, int index) {
  HapticFeedback.selectionClick();
  return Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.black,
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (_, __, ___) => _PagesViewer(initial: index),
    transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
  ));
}

class _PagesViewer extends ConsumerStatefulWidget {
  const _PagesViewer({required this.initial});
  final int initial;

  @override
  ConsumerState<_PagesViewer> createState() => _PagesViewerState();
}

class _PagesViewerState extends ConsumerState<_PagesViewer> {
  late final PageController _pc = PageController(initialPage: widget.initial);
  late int _i = widget.initial;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _remove({bool retake = false}) {
    HapticFeedback.mediumImpact();
    final n = ref.read(rxDraftProvider).length;
    ref.read(rxDraftProvider.notifier).removeAt(_i);
    if (n <= 1 || retake) {
      Navigator.of(context).pop();
      if (retake) toast(context, 'Take page ${_i + 1} again');
      return;
    }
    setState(() => _i = _i.clamp(0, n - 2));
  }

  @override
  Widget build(BuildContext context) {
    final pages = ref.watch(rxDraftProvider);
    final pad = MediaQuery.paddingOf(context);
    if (pages.isEmpty) return const SizedBox.shrink();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: kCamera,
        child: Stack(children: [
          Positioned.fill(
            child: PageView.builder(
              controller: _pc,
              itemCount: pages.length,
              onPageChanged: (i) => setState(() => _i = i),
              itemBuilder: (_, i) => InteractiveViewer(
                maxScale: 5,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, pad.top + 64, 16, pad.bottom + 110),
                  child: Hero(
                    tag: 'rx-page-$i',
                    child: ClipRRect(borderRadius: BorderRadius.circular(16), child: _pageImage(pages[i])),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: pad.top + 10,
            left: 16,
            right: 16,
            child: Row(children: [
              _GlassCircle(icon: CupertinoIcons.xmark, label: 'Close', onTap: () => Navigator.of(context).pop()),
              Expanded(
                child: Center(child: T('Page ${_i + 1} of ${pages.length}', size: 15, w: 800, color: Colors.white)),
              ),
              _GlassCircle(icon: CupertinoIcons.trash, label: 'Delete page', onTap: _remove),
            ]),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: pad.bottom + 16,
            child: Row(children: [
              Expanded(
                child: _GlassPill(
                  icon: CupertinoIcons.camera_rotate,
                  label: 'Retake',
                  onTap: () => _remove(retake: true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _GlassPill(
                  icon: CupertinoIcons.check_mark,
                  label: 'Looks good',
                  primary: true,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _GlassCircle extends StatelessWidget {
  const _GlassCircle({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
        scale: 0.9,
        label: label,
        onTap: onTap,
        child: ClipOval(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0x33FFFFFF),
                border: Border.all(color: const Color(0x40FFFFFF)),
              ),
              child: Icon(icon, size: 19, color: Colors.white),
            ),
          ),
        ),
      );
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.icon, required this.label, required this.onTap, this.primary = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) => Tap(
        scale: 0.95,
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              height: 54,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: primary ? _mint : const Color(0x2EFFFFFF),
                border: Border.all(color: primary ? const Color(0x66FFFFFF) : const Color(0x40FFFFFF)),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 18, color: primary ? kNavy : Colors.white),
                const SizedBox(width: 8),
                Flexible(child: T(label, size: 15, w: 800, color: primary ? kNavy : Colors.white, maxLines: 1, ellipsis: true)),
              ]),
            ),
          ),
        ),
      );
}
