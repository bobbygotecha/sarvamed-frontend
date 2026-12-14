import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/live_config.dart';
import '../../core/providers.dart';

import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../kit/swara.dart';
import '../nav.dart';

/// The empty-tab body: Swara in a dashed disc, a title, a line and actions.
class EmptyBody extends StatelessWidget {
  const EmptyBody(
      {super.key,
      required this.frames,
      required this.title,
      required this.body,
      required this.cta,
      required this.ctaIcon,
      required this.onCta,
      this.link,
      this.onLink});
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
              const Positioned.fill(child: Dashed(circle: true, stroke: 1, color: kSapphire18, dash: 4, gap: 4, child: SizedBox.expand())),
              Positioned.fill(
                left: 10,
                top: 10,
                right: 10,
                bottom: 10,
                child: Container(
                    decoration: const BoxDecoration(
                        shape: BoxShape.circle, gradient: RadialGradient(colors: [Colors.white, kMist], stops: [0, 0.7]))),
              ),
              Padding(padding: const EdgeInsets.only(top: 6), child: MascotFrames(frames, size: 180, halo: kWhite00)),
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
          frames: const [
            '8e87d77bd9935fe9245a22fa339f1f3f.png',
            'd85e4e1c6529a3622d2042204de59656.png',
            '3569b2ad85c2b6a29ab8c99e860d5442.png'
          ],
          title: 'Your health records live here',
          body: 'Prescriptions and lab reports for the whole family, safe and easy to find when a doctor asks.',
          cta: 'Add your first record',
          ctaIcon: 'kf50bdb',
          onCta: () => go(context, 'RxUpload'),
        ),
      );
}

class _Problem extends StatefulWidget {
  const _Problem(
      {required this.title,
      required this.body,
      this.code,
      required this.halo,
      required this.cta,
      required this.ctaIcon,
      required this.link,
      required this.onLink});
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
    // Really asks the server, and goes back only when it answers.
    final api = ProviderScope.containerOf(context, listen: false).read(apiClientProvider);
    var ok = true;
    try {
      await api.getMap('/me');
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      back(context);
    } else {
      toast(context, 'Still can’t connect. Try again in a moment.');
    }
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
              : PrimaryButton(widget.cta,
                  icon: widget.ctaIcon == null ? null : Sv(widget.ctaIcon!, size: 18, color: Colors.white), onTap: _retry),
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
        halo: kHalo45,
        cta: 'Try again',
        ctaIcon: null,
        link: 'Open saved records',
        onLink: () => go(context, 'Records'),
      );
}

class MoreServicesScreen extends ConsumerWidget {
  const MoreServicesScreen({super.key});

  /// The four main ways to get care, as large cards.
  static const _care = [
    ('k5fe844', 'Medicines', 'Delivered today', 'Search', [kCobalt, kNavy]),
    ('k563048', 'Doctor', 'Consult in 10 min', 'DocHome', [Color(0xFF2F6E6B), Color(0xFF173F3D)]),
    ('k5e70c7', 'Lab tests', 'Sample from home', 'LabHome', [Color(0xFF6A4FA3), Color(0xFF2E2352)]),
    ('k75fa5b', 'Upload Rx', 'Checked by a pharmacist', 'RxUpload', [Color(0xFFB0662A), Color(0xFF5A3214)]),
  ];

  static const _health = [
    ('k203295', 'Records', 'Prescriptions and reports', 'Records', Tone.blue),
    ('k30df1d', 'Family', 'Everyone you care for', 'FamilyHub', Tone.teal),
    ('k46a690', 'Refills', 'Reorder before you run out', 'Refill', Tone.green),
    ('kaac9a5', 'Reminders', 'Doses, refills and quiet hours', 'NotifSettings', Tone.amber),
    ('k1e95e6', 'Health ID', 'Link ABHA for each person', 'ABHA', Tone.blue),
  ];

  static const _more = [
    ('k4d7b0e', 'Orders', 'Track and reorder', 'Orders', Tone.neutral),
    ('k5152ef', 'Our pharmacy', 'Licences and pharmacists', 'Pharmacy', Tone.green),
    ('k03f95d', 'Help', 'Chat with us, any time', 'Help', Tone.neutral),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only what's live.
    final live = ref.watch(liveConfigProvider);
    final care = [for (final c in _care) if (live.allows(c.$4)) c];
    final health = [for (final r in _health) if (live.allows(r.$4)) r];
    Widget careCard(int k) {
      final (icon, title, sub, to, colors) = care[k];
      return FadeIn(
        delay: Duration(milliseconds: 40 * k),
        child: Tap(
          scale: 0.96,
          onTap: () => go(context, to),
          child: Container(
            height: 132,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
              boxShadow: [sh(0, 10, 22, colors.last.withValues(alpha: 0.28))],
            ),
            child: Stack(children: [
              Positioned(
                right: -26,
                top: -26,
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kWhite14, width: 1.5)),
                ),
              ),
              Positioned(
                right: -8,
                top: -8,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kWhite10, width: 1.5)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 13),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration:
                        BoxDecoration(color: kWhite16, borderRadius: BorderRadius.circular(13), border: Border.all(color: kWhite22)),
                    child: Center(child: Sv(icon, size: 19, color: Colors.white)),
                  ),
                  const Spacer(),
                  T(title, size: 17, w: 800, ls: -0.01, color: Colors.white, ellipsis: true),
                  const SizedBox(height: 2),
                  T(sub, size: 12, color: kOnDarkHi, ellipsis: true),
                ]),
              ),
            ]),
          ),
        ),
      );
    }

    Widget group(String title, List<(String, String, String, String, Tone)> rows) => NGroup(
          title: title,
          [
            for (final r in rows)
              NRow(
                leading: IconTile(r.$1, tone: r.$5, radius: 12),
                title: r.$2,
                sub: r.$3,
                chevron: true,
                onTap: () => go(context, r.$4),
              ),
          ],
        );

    return NScreen(
      headerHeight: 84,
      header: const TopBar(title: 'All services', sub: 'Everything SarvaMed does for your family', titleSize: 19),
      slivers: [
        box(
          VStack(gap: 26, [
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(padding: EdgeInsets.fromLTRB(4, 0, 0, 10), child: Label('GET CARE')),
              for (var k = 0; k < care.length; k += 2) ...[
                if (k > 0) const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: careCard(k)),
                  const SizedBox(width: 12),
                  Expanded(child: k + 1 < care.length ? careCard(k + 1) : const SizedBox()),
                ]),
              ],
            ]),
            group('YOUR FAMILY’S HEALTH', health),
            group('MORE', [
              for (final r in _more)
                if (r.$4 == 'Help' && !live.on(Feature.supportChat)) (r.$1, r.$2, 'Call or message us', r.$4, r.$5) else r,
            ]),
            Tap(
              scale: 0.98,
              onTap: () => go(context, 'Help'),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: kBlueWash, borderRadius: BorderRadius.circular(20), border: Border.all(color: kSky)),
                child: Row(children: [
                  const SwaraAvatar(size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const T('Can’t find something?', size: 15, w: 800),
                      T(live.on(Feature.swara) ? 'Ask Swara or chat with our team' : 'Call or message our team', size: 13, color: kSub),
                    ]),
                  ),
                  const Sv('k2f45b7', size: 18, color: kSapphire),
                ]),
              ),
            ),
          ]),
          t: 6,
          b: 24,
        ),
      ],
    );
  }
}
