import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../kit/kit.dart';
import '../kit/rx_paper.dart';
import '../nav.dart';

/// The camera viewfinder (a mock: the app shows the sample prescription).
class RxCameraScreen extends StatefulWidget {
  const RxCameraScreen({super.key, this.addPage = false});

  /// Opened from Review to add a page: the shot returns there.
  final bool addPage;

  @override
  State<RxCameraScreen> createState() => _RxCameraScreenState();
}

class _RxCameraScreenState extends State<RxCameraScreen> with SingleTickerProviderStateMixin {
  bool _flash = false;
  bool _shot = false;
  late final AnimationController _scan = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));

  @override
  void initState() {
    super.initState();
    if (!motionOff) _scan.repeat(reverse: true);
  }

  @override
  void dispose() {
    _scan.dispose();
    super.dispose();
  }

  Future<void> _take() async {
    HapticFeedback.heavyImpact();
    setState(() => _shot = true);
    await Future<void>.delayed(const Duration(milliseconds: 180));
    if (!mounted) return;
    setState(() => _shot = false);
    if (widget.addPage) {
      Navigator.of(context).pop(true);
    } else {
      go(context, 'RxReview');
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: const Color(0xFF0E0E10),
        body: Stack(children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.1),
                  radius: 0.9,
                  colors: [Color(0xFF3A3A3C), Color(0xFF1C1C1E), Color(0xFF0E0E10)],
                  stops: [0, 0.7, 1],
                ),
              ),
            ),
          ),
          Positioned(
            top: top + 168,
            left: 0,
            right: 0,
            child: Center(
              child: Transform.rotate(
                angle: -2.5 * 3.14159 / 180,
                child: Container(
                  decoration: BoxDecoration(boxShadow: [sh(0, 30, 60, const Color(0x80000000))]),
                  child: const SizedBox(width: 250, height: 334, child: FittedBox(child: RxPaper())),
                ),
              ),
            ),
          ),
          // frame corners and a scanning line
          Positioned(
            top: top + 150,
            left: 0,
            right: 0,
            child: Center(
              child: SizedBox(
                width: 290,
                height: 372,
                child: Stack(children: [
                  ..._corners(),
                  AnimatedBuilder(
                    animation: _scan,
                    builder: (_, __) => Positioned(
                      left: 12,
                      right: 12,
                      top: 16 + 336 * Curves.easeInOut.transform(_scan.value),
                      child: Container(
                        height: 2,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0x003FBF7F), Color(0xFF3FBF7F), Color(0x003FBF7F)]),
                          boxShadow: [sh(0, 0, 12, const Color(0x993FBF7F))],
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
          Positioned(
            top: top + 18,
            left: 20,
            right: 20,
            child: Row(children: [
              _round('k00325b', () => back(context)),
              const Expanded(child: T('Scan prescription', size: 16, w: 700, color: Colors.white, align: TextAlign.center)),
              _round('k6f05c5', () {
                HapticFeedback.selectionClick();
                setState(() => _flash = !_flash);
              }, on: _flash),
            ]),
          ),
          Positioned(
            top: top + 96,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(color: const Color(0xE61E6B45), borderRadius: BorderRadius.circular(999)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Sv('k4ccb9c', size: 15, color: Colors.white),
                  SizedBox(width: 8),
                  T('Edges detected · hold steady', size: 13, w: 700, color: Colors.white),
                ]),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(28, 22, 28, bottom > 0 ? bottom + 8 : 30),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0xBF000000)],
                  stops: [0, 0.4],
                ),
              ),
              child: Column(children: [
                const T('Fit the whole page inside the frame, in good light', size: 14, color: Color(0xFFE7EBF2), align: TextAlign.center),
                const SizedBox(height: 22),
                Row(children: [
                  Tap(
                    scale: 0.92,
                    onTap: () => widget.addPage ? Navigator.of(context).pop(true) : go(context, 'RxReview'),
                    child: Container(
                      width: 52,
                      height: 52,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: const Color(0xFFFFFEFB),
                        border: Border.all(color: const Color(0xB3FFFFFF), width: 2),
                      ),
                      child: const FittedBox(fit: BoxFit.fitWidth, alignment: Alignment.topCenter, child: RxPaper()),
                    ),
                  ),
                  const Spacer(),
                  Tap(
                    scale: 0.9,
                    haptic: false,
                    onTap: _take,
                    child: Container(
                      width: 78,
                      height: 78,
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
                      alignment: Alignment.center,
                      child: Container(width: 62, height: 62, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(width: 52, child: T('AUTO', size: 12, w: 700, color: Color(0xFFC9D6EA), align: TextAlign.center)),
                ]),
              ]),
            ),
          ),
          IgnorePointer(
            child: AnimatedOpacity(
              opacity: _shot ? 0.9 : 0,
              duration: const Duration(milliseconds: 90),
              child: const ColoredBox(color: Colors.white, child: SizedBox.expand()),
            ),
          ),
        ]),
      ),
    );
  }

  List<Widget> _corners() {
    const c = Color(0xFFFFFFFF);
    Widget corner(Alignment a) => Align(
          alignment: a,
          child: SizedBox(
            width: 34,
            height: 34,
            child: CustomPaint(painter: _Corner(a, c)),
          ),
        );
    return [corner(Alignment.topLeft), corner(Alignment.topRight), corner(Alignment.bottomLeft), corner(Alignment.bottomRight)];
  }

  Widget _round(String icon, VoidCallback onTap, {bool on = false}) => Tap(
        scale: 0.9,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 44,
          height: 44,
          decoration: BoxDecoration(shape: BoxShape.circle, color: on ? const Color(0xFFFFD60A) : const Color(0x1FFFFFFF)),
          child: Center(child: Sv(icon, size: 19, color: on ? Colors.black : Colors.white)),
        ),
      );
}

class _Corner extends CustomPainter {
  _Corner(this.a, this.c);
  final Alignment a;
  final Color c;

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = c
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final x = a.x < 0 ? 2.0 : s.width - 2;
    final y = a.y < 0 ? 2.0 : s.height - 2;
    final dx = a.x < 0 ? 1.0 : -1.0;
    final dy = a.y < 0 ? 1.0 : -1.0;
    final path = Path()
      ..moveTo(x, y + dy * 26)
      ..lineTo(x, y + dy * 8)
      ..quadraticBezierTo(x, y, x + dx * 8, y)
      ..lineTo(x + dx * 26, y);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_Corner old) => false;
}
