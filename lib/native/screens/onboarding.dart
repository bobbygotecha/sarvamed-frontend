import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';

/// The onboarding step layout: step dots, Swara, and a frosted sheet.
class _Onboard extends StatelessWidget {
  const _Onboard({required this.step, required this.mascot, required this.title, required this.sub, required this.body, required this.cta, required this.onCta, required this.skip, required this.onSkip, this.mascotSize = 232});
  final int step;
  final String mascot;
  final double mascotSize;
  final String title;
  final String sub;
  final Widget body;
  final String cta;
  final VoidCallback? onCta;
  final String skip;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return scene(children: [
      const SoftBackdrop(centerY: 0.22),
      Positioned.fill(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(height: top + 28),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: SizedBox(
              height: 44,
              child: Row(children: [
                IconBtn('kb9f58a', label: 'Back', onTap: () => back(context)),
                const Spacer(),
                T('Step $step of 3', size: 13, w: 700, color: kBody),
                const SizedBox(width: 10),
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: 16,
                    height: 5,
                    decoration: BoxDecoration(color: i < step ? kSapphire : const Color(0xFFCCD6E4), borderRadius: BorderRadius.circular(5)),
                  ),
                ],
              ]),
            ),
          ),
          SizedBox(
            height: mascotSize - 42,
            child: OverflowBox(
              maxHeight: mascotSize,
              alignment: Alignment.topCenter,
              child: Transform.translate(offset: const Offset(0, -12), child: MascotFrames([mascot], size: mascotSize - 10)),
            ),
          ),
          Expanded(
            child: GlassSheet(
              padding: const EdgeInsets.fromLTRB(24, 26, 24, 28),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                T(title, size: 26, w: 800, lh: 1.15, ls: -0.02),
                const SizedBox(height: 6),
                T(sub, size: 15, lh: 1.5, color: kBody),
                Expanded(child: SingleChildScrollView(physics: const BouncingScrollPhysics(), child: body)),
                const SizedBox(height: 12),
                PrimaryButton(cta, trailingArrow: true, enabled: onCta != null, onTap: onCta),
                const SizedBox(height: 4),
                SizedBox(height: 44, child: Center(child: LinkButton(skip, onTap: onSkip))),
              ]),
            ),
          ),
        ]),
      ),
    ]);
  }
}

class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  final Set<String> _on = {'Papa', 'Maa'};

  @override
  Widget build(BuildContext context) {
    final n = _on.length;
    return _Onboard(
      step: 2,
      mascot: '1a667929f10626ea018fb26116d3d21f.png',
      title: 'Who do you care for?',
      sub: 'Manage their medicines, refills and records together.',
      cta: n == 0 ? 'Continue' : 'Continue with $n ${n == 1 ? 'person' : 'people'}',
      onCta: () {
        HapticFeedback.mediumImpact();
        go(context, 'Permissions');
      },
      skip: 'I\'ll do this later',
      onSkip: () => go(context, 'Permissions'),
      body: Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.0,
            padding: EdgeInsets.zero,
            children: [for (final p in const ['Papa', 'Maa', 'Spouse', 'Child', 'Grandparent', 'Someone else']) _tile(p)],
          ),
          const SizedBox(height: 16),
          const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Sv('k6f964a', size: 16, color: kBody),
            SizedBox(width: 8),
            Expanded(child: T('Each person\'s records stay private and are shared only with consent.', size: 13, lh: 1.45, color: kBody)),
          ]),
        ]),
      ),
    );
  }

  Widget _tile(String p) {
    final on = _on.contains(p);
    return Tap(
      scale: 0.94,
      haptic: false,
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => on ? _on.remove(p) : _on.add(p));
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        decoration: BoxDecoration(
          color: on ? const Color(0xFFEEF3FB) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: on ? kSapphire : const Color(0xFFCCD6E4), width: on ? 2 : 1),
          boxShadow: on ? const [] : [sh(0, 6, 14, const Color(0x0D10243E))],
        ),
        child: Stack(children: [
          Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 40,
                height: 40,
                decoration: BoxDecoration(shape: BoxShape.circle, color: on ? kSapphire : const Color(0xFFE7EBF2)),
                child: Center(child: Sv('k943e78', size: p == 'Child' ? 17 : 22, color: on ? Colors.white : kSapphire)),
              ),
              const SizedBox(height: 8),
              T(p, size: 14, w: 700, maxLines: 1, ellipsis: true),
            ]),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: AnimatedScale(
              scale: on ? 1 : 0,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              child: Container(
                width: 20,
                height: 20,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: kSapphire),
                child: const Center(child: Sv('kb10611', size: 12, color: Colors.white)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  final Map<String, bool> _on = {'Notifications': true, 'Camera': true, 'Photos and files': true, 'Location': false};

  @override
  Widget build(BuildContext context) {
    final n = _on.values.where((v) => v).length;
    Widget row(String icon, String t, String s, {bool rec = false, bool line = true}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(border: line ? const Border(top: BorderSide(color: Color(0xFFE7EBF2))) : null),
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: const Color(0xFFE7EBF2), borderRadius: BorderRadius.circular(13)),
              child: Center(child: Sv(icon, size: 20, color: kSapphire)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  T(t, size: 15, w: 700),
                  if (rec) const Pill('Recommended', bg: Color(0xFFE7EBF2), size: 13, h: 22, padX: 8),
                ]),
                const SizedBox(height: 2),
                T(s, size: 13, lh: 1.4, color: kBody),
              ]),
            ),
            NSwitch(value: _on[t]!, onChanged: (v) => setState(() => _on[t] = v)),
          ]),
        );
    void done() {
      HapticFeedback.heavyImpact();
      Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
      GoRouter.of(context).go('/home');
    }

    return _Onboard(
      step: 3,
      mascot: '4322312b3d85c023fe4ff9ffe936536a.png',
      mascotSize: 212,
      title: 'A few permissions',
      sub: 'So we can remind you on time and handle prescriptions faster.',
      cta: n == 0 ? 'Continue' : 'Allow $n and continue',
      onCta: done,
      skip: 'Not now',
      onSkip: done,
      body: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          row('k67484c', 'Notifications', 'Refill reminders and order updates', rec: true, line: false),
          row('k4e172c', 'Camera', 'Scan prescriptions and reports'),
          row('kd8e450', 'Photos and files', 'Upload prescriptions you already have'),
          row('kaa5704', 'Location', 'Check delivery and find nearby pharmacies'),
          const SizedBox(height: 10),
          const T('Your phone will ask to confirm each one. You can change them anytime in Settings.', size: 13, color: kSub),
        ]),
      ),
    );
  }
}

class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget step(String n, String t, String s, {bool done = false, String? target}) => Opacity(
          opacity: done ? 0.75 : 1,
          child: Tap(
            scale: 0.98,
            onTap: target == null ? null : () => go(context, target),
            child: Card2(
              shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
              child: Row(children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done ? const Color(0xFF1E6B45) : null,
                    border: done ? null : Border.all(color: const Color(0xFFC3CEDD), width: 2),
                  ),
                  child: Center(child: done ? const Sv('k4bdee8', size: 15, color: Colors.white) : T(n, size: 13, w: 800, color: kMuted)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T(t, size: 15, w: 700, color: done ? kSub : kInk, decoration: done ? TextDecoration.lineThrough : null),
                    T(s, size: 13, color: kSub),
                  ]),
                ),
                if (done) const T('Done', size: 13, w: 700, color: Color(0xFF1E6B45)) else const Sv('k619d45', size: 18, color: kMuted),
              ]),
            ),
          ),
        );
    return NScreen(
      headerHeight: 80,
      header: const TopBar(title: 'Finish setting up', titleSize: 19),
      slivers: [
        box(
          VStack(gap: 14, [
            Layered(
              padding: const EdgeInsets.all(20),
              base: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(begin: Alignment(-0.4, -1), end: Alignment(0.4, 1), colors: [Color(0xFF142E52), Color(0xFF10243E)]),
              ),
              overlay: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const RadialGradient(center: Alignment(0.8, -1), radius: 1.1, colors: [Color(0xFF2A5590), Color(0x002A5590)], stops: [0, 0.7]),
              ),
              child: Row(children: [
                SizedBox(
                  width: 72,
                  height: 72,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: motionOff ? 0.5 : 0, end: 0.5),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => CustomPaint(
                      painter: _Ring(v),
                      child: const Center(child: T('2/4', size: 18, w: 800, color: Colors.white)),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T('You’re halfway there', size: 18, w: 800, color: Colors.white),
                    SizedBox(height: 4),
                    T('Two quick steps left. Takes about a minute.', size: 13, lh: 1.45, color: Color(0xFFC9D6EA)),
                  ]),
                ),
              ]),
            ),
            step('1', 'Verify your number', '+91 98765 43210', done: true),
            step('2', 'Complete your profile', 'Name, date of birth and PIN', done: true, target: 'EditProfile'),
            step('3', 'Add your family', 'Order and set reminders for them', target: 'Family'),
            step('4', 'Turn on refill reminders', 'Never run out of a medicine', target: 'Permissions'),
          ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size s) {
    final r = (Offset.zero & s).deflate(4);
    canvas.drawArc(r, 0, 6.2832, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..color = const Color(0x26FFFFFF));
    canvas.drawArc(r, -1.5708, 6.2832 * v, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFB4CCCB));
  }

  @override
  bool shouldRepaint(_Ring old) => old.v != v;
}
