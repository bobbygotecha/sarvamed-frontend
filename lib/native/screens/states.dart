import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';

/// The empty-tab body: Swara in a dashed disc, a title, a line and actions.
class EmptyBody extends StatelessWidget {
  const EmptyBody({super.key, required this.frames, required this.title, required this.body, required this.cta, required this.ctaIcon, required this.onCta, this.link, this.onLink});
  final List<String> frames;
  final String title;
  final String body;
  final String cta;
  final String ctaIcon;
  final VoidCallback onCta;
  final String? link;
  final VoidCallback? onLink;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: 200,
            height: 200,
            child: Stack(alignment: Alignment.center, children: [
              Positioned.fill(child: CustomPaint(painter: _DashCircle())),
              Positioned.fill(
                left: 10,
                top: 10,
                right: 10,
                bottom: 10,
                child: Container(decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Colors.white, Color(0xFFE7EBF2)], stops: [0, 0.7]))),
              ),
              Padding(padding: const EdgeInsets.only(top: 6), child: MascotFrames(frames, size: 180, halo: const Color(0x00FFFFFF))),
            ]),
          ),
          const SizedBox(height: 18),
          T(title, size: 22, w: 800, ls: -0.02, align: TextAlign.center),
          const SizedBox(height: 8),
          T(body, size: 15, lh: 1.5, color: kBody, align: TextAlign.center),
          const SizedBox(height: 22),
          PrimaryButton(cta, icon: Sv(ctaIcon, size: 19, color: Colors.white), onTap: onCta),
          if (link != null) ...[const SizedBox(height: 4), SizedBox(height: 48, child: Center(child: LinkButton(link!, onTap: onLink)))],
        ]),
      );
}

class _DashCircle extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = const Color(0x2E193A65)
      ..style = PaintingStyle.stroke;
    const n = 80;
    for (var i = 0; i < n; i++) {
      canvas.drawArc((Offset.zero & s).deflate(0.5), i * 6.2832 / n, 3.1416 / n, false, p);
    }
  }

  @override
  bool shouldRepaint(_DashCircle old) => false;
}

class _EmptyTab extends StatelessWidget {
  const _EmptyTab({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return scene(children: [
      Padding(
        padding: EdgeInsets.fromLTRB(20, top + 22, 20, bottom + 110),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          T(title, size: 28, w: 800, ls: -0.025),
          Expanded(child: Center(child: SingleChildScrollView(child: child))),
        ]),
      ),
    ]);
  }
}

class OrdersEmptyScreen extends StatelessWidget {
  const OrdersEmptyScreen({super.key});

  @override
  Widget build(BuildContext context) => _EmptyTab(title: 'Orders', child: ordersEmptyBody(context));
}

Widget ordersEmptyBody(BuildContext context) => EmptyBody(
      frames: const ['1a667929f10626ea018fb26116d3d21f.png'],
      title: 'No orders yet',
      body: 'Upload a prescription and a pharmacist will have your medicines ready in about 10 minutes.',
      cta: 'Upload prescription',
      ctaIcon: 'k2ed41c',
      onCta: () => go(context, 'RxUpload'),
      link: 'Search medicines',
      onLink: () => go(context, 'Search'),
    );

class RecordsEmptyScreen extends StatelessWidget {
  const RecordsEmptyScreen({super.key});

  @override
  Widget build(BuildContext context) => _EmptyTab(
        title: 'Records',
        child: EmptyBody(
          frames: const ['8e87d77bd9935fe9245a22fa339f1f3f.png', 'd85e4e1c6529a3622d2042204de59656.png', '3569b2ad85c2b6a29ab8c99e860d5442.png'],
          title: 'Your health records live here',
          body: 'Prescriptions and lab reports for the whole family, safe and easy to find when a doctor asks.',
          cta: 'Add your first record',
          ctaIcon: 'kf50bdb',
          onCta: () => go(context, 'RxUpload'),
        ),
      );
}

class _Problem extends StatefulWidget {
  const _Problem({required this.title, required this.body, this.code, required this.halo, required this.cta, required this.ctaIcon, required this.link, required this.onLink});
  final String title;
  final String body;
  final String? code;
  final Color halo;
  final String cta;
  final String? ctaIcon;
  final String link;
  final VoidCallback onLink;

  @override
  State<_Problem> createState() => _ProblemState();
}

class _ProblemState extends State<_Problem> {
  bool _busy = false;

  Future<void> _retry() async {
    HapticFeedback.mediumImpact();
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    setState(() => _busy = false);
    back(context);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return scene(children: [
      const SoftBackdrop(),
      Positioned.fill(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 0, 28, 40),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            MascotFrames(MascotFrames.worried, halo: widget.halo),
            const SizedBox(height: 10),
            T(widget.title, size: 25, w: 800, ls: -0.02, align: TextAlign.center),
            const SizedBox(height: 8),
            T(widget.body, size: 15, lh: 1.5, color: kBody, align: TextAlign.center),
            if (widget.code != null) ...[const SizedBox(height: 14), T(widget.code!, size: 12, color: kMuted)],
          ]),
        ),
      ),
      Positioned(
        left: 20,
        right: 20,
        bottom: bottom > 0 ? bottom : 22,
        child: Column(children: [
          _busy
              ? const PrimaryButton('Trying…', enabled: false)
              : PrimaryButton(widget.cta, icon: widget.ctaIcon == null ? null : Sv(widget.ctaIcon!, size: 18, color: Colors.white), onTap: _retry),
          const SizedBox(height: 4),
          SizedBox(height: 48, child: Center(child: LinkButton(widget.link, onTap: widget.onLink))),
        ]),
      ),
    ]);
  }
}

class ErrorStateScreen extends StatelessWidget {
  const ErrorStateScreen({super.key});

  @override
  Widget build(BuildContext context) => _Problem(
        title: 'Something went wrong',
        body: 'We couldn’t load this page. It’s not you, it’s us. Please try again in a moment.',
        code: 'Error code SM-503',
        halo: const Color(0x66E9C08F),
        cta: 'Try again',
        ctaIcon: 'kdc769f',
        link: 'Contact support',
        onLink: () => go(context, 'Help'),
      );
}

class OfflineScreen extends StatelessWidget {
  const OfflineScreen({super.key});

  @override
  Widget build(BuildContext context) => _Problem(
        title: 'You’re offline',
        body: 'Check your internet connection. Your saved records and prescriptions still work offline.',
        halo: const Color(0x7396B9F0),
        cta: 'Try again',
        ctaIcon: null,
        link: 'Open saved records',
        onLink: () => go(context, 'Records'),
      );
}

class MoreServicesScreen extends StatelessWidget {
  const MoreServicesScreen({super.key});

  static const _items = [
    ('k5fe844', 'Medicines', 'Search'),
    ('k75fa5b', 'Upload Rx', 'RxUpload'),
    ('k563048', 'Doctor', 'DocHome'),
    ('k5e70c7', 'Lab tests', 'LabHome'),
    ('k46a690', 'Refills', 'Refill'),
    ('k203295', 'Records', 'Records'),
    ('k30df1d', 'Family', 'FamilyHub'),
    ('k4d7b0e', 'Orders', 'Orders'),
    ('k1e95e6', 'Health ID', 'ABHA'),
    ('kaac9a5', 'Reminders', 'NotifSettings'),
    ('k5152ef', 'Pharmacy', 'Pharmacy'),
    ('k03f95d', 'Help', 'Help'),
  ];

  @override
  Widget build(BuildContext context) {
    return NScreen(
      headerHeight: 80,
      header: const TopBar(title: 'All services', titleSize: 19),
      slivers: [
        box(
          VStack(gap: 20, [
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.86,
              children: [
                for (final (k, s) in _items.indexed)
                  FadeIn(
                    delay: Duration(milliseconds: 25 * k),
                    child: Tap(
                      scale: 0.92,
                      onTap: () => go(context, s.$3),
                      child: Container(
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: [sh(0, 6, 18, const Color(0x0F10243E))]),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Container(width: 44, height: 44, decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(12)), child: Center(child: Sv(s.$1, size: 19, color: kSapphire))),
                          const SizedBox(height: 8),
                          T(s.$2, size: 12, w: 700),
                        ]),
                      ),
                    ),
                  ),
              ],
            ),
            Tap(
              scale: 0.98,
              onTap: () => go(context, 'DocHome'),
              child: Layered(
                padding: const EdgeInsets.all(18),
                base: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(begin: Alignment(-0.4, -1), end: Alignment(0.4, 1), colors: [Color(0xFF142E52), Color(0xFF10243E)]),
                ),
                overlay: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const RadialGradient(center: Alignment(0.8, -1), radius: 1.1, colors: [Color(0xFF2A5590), Color(0x002A5590)], stops: [0, 0.7]),
                ),
                child: Row(children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x2EFFFFFF))),
                    child: const Center(child: Sv('ka53659', size: 22, color: Colors.white)),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('Not feeling well?', size: 16, w: 800, color: Colors.white),
                      T('Talk to a doctor in under 10 minutes', size: 13, color: Color(0xFFC9D6EA)),
                    ]),
                  ),
                  const Sv('k2f45b7', size: 18, color: Colors.white),
                ]),
              ),
            ),
          ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }
}
