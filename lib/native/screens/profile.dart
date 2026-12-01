import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../dc/dc_native.dart' show dcPickDate, dcPickOne, dcPickText;
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';

const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

DateTime? _parse(String s) {
  final p = s.split(' ');
  if (p.length != 3) return null;
  final m = _mon.indexOf(p[1]);
  return m < 0 ? null : DateTime(int.tryParse(p[2]) ?? 1990, m + 1, int.tryParse(p[0]) ?? 1);
}

/// A label + borderless input inside a white group cell.
class _Cell extends StatelessWidget {
  const _Cell({required this.label, required this.child, this.right = false, this.bottom = true, this.note});
  final Widget label;
  final Widget child;
  final bool right;
  final bool bottom;
  final String? note;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: bottom ? const BorderSide(color: kLine) : BorderSide.none,
            right: right ? const BorderSide(color: kLine) : BorderSide.none,
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          label,
          const SizedBox(height: 2),
          child,
          if (note != null) ...[const SizedBox(height: 4), T(note!, size: 12, color: kMuted)],
        ]),
      );
}

Widget _input(TextEditingController c, {TextInputType? kb, double? width, List<TextInputFormatter>? f}) => SizedBox(
      width: width,
      child: Material(
        type: MaterialType.transparency,
        child: TextField(
          controller: c,
          keyboardType: kb,
          inputFormatters: f,
          cursorColor: kSapphire,
          style: ts(size: 16, w: 700),
          decoration: const InputDecoration.collapsed(hintText: ''),
        ),
      ),
    );

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _name = TextEditingController(text: 'Ananya Sharma');
  final _email = TextEditingController(text: 'ananya.sharma@gmail.com');
  final _h = TextEditingController(text: '162');
  final _w = TextEditingController(text: '58');
  String _dob = '14 Feb 1995';
  String _gender = 'Female';
  String _blood = 'B+';
  List<String> _allergies = ['Penicillin'];

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    const lab = TextStyle(fontFamily: kFont, fontSize: 12, fontWeight: FontWeight.w700, color: kSub);
    Widget label(String t) => Text(t, style: lab);
    Widget picker(String v, String icon, VoidCallback onTap) => Tap(
          scale: 0.98,
          onTap: onTap,
          child: Row(children: [
            Expanded(child: T(v, size: 16, w: 700, maxLines: 1, ellipsis: true)),
            Sv(icon, size: 17, color: kSub),
          ]),
        );
    Widget group(List<Widget> cells) => Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: [sh(0, 6, 18, const Color(0x0F10243E))]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells),
        );
    Widget section(Widget title, Widget body) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(4, 0, 0, 8), child: title),
          body,
        ]);
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: NScreen(
        underStatusBar: true,
        darkTop: true,
        bottom: BottomBar(
          child: PrimaryButton('Save changes', onTap: () {
            HapticFeedback.mediumImpact();
            toast(context, 'Profile saved');
            back(context);
          }),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Stack(children: [
              Positioned(left: 0, right: 0, top: -600, height: 601, child: Container(color: const Color(0xFF0C1D33))),
              Layered(
                padding: EdgeInsets.fromLTRB(20, top + 18, 20, 26),
                base: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0C1D33), Color(0xFF142E52)])),
                overlay: const BoxDecoration(gradient: RadialGradient(center: Alignment(0.7, -1), radius: 1.2, colors: [Color(0xFF2A5590), Color(0x002A5590)], stops: [0, 0.6])),
                child: Stack(children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 40,
                    child: Center(child: Container(width: 220, height: 220, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x24B4CCCB))))),
                  ),
                  Column(children: [
                    Row(children: [
                      BackSquare(dark: true, onTap: () => back(context)),
                      const SizedBox(width: 12),
                      const Expanded(child: T('Edit profile', size: 17, w: 800, color: Colors.white)),
                    ]),
                    const SizedBox(height: 4),
                    SizedBox(
                      width: 100,
                      height: 100,
                      child: Stack(clipBehavior: Clip.none, children: [
                        Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFFB4CCCB), width: 3),
                            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF6F7F8), Color(0xFFDCE6F0)]),
                            boxShadow: [sh(0, 16, 30, const Color(0x59000000))],
                          ),
                          child: const Center(child: T('AS', size: 32, w: 800, color: kSapphire)),
                        ),
                        Positioned(
                          right: 2,
                          bottom: 2,
                          child: Tap(
                            scale: 0.88,
                            onTap: () => dcPickOne(context, 'Profile photo', const ['Take photo', 'Choose from library', 'Remove photo']),
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: const Color(0xFF142E52), width: 3)),
                              child: const Center(child: Sv('k180b96', size: 16, color: kSapphire)),
                            ),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    ListenableBuilder(listenable: _name, builder: (_, __) => T(_name.text.isEmpty ? 'Your name' : _name.text, size: 20, w: 800, ls: -0.015, color: Colors.white)),
                    const SizedBox(height: 2),
                    const T('Member since Oct 2026 · ABHA linked', size: 13, color: Color(0xFFC9D6EA)),
                  ]),
                ]),
              ),
            ]),
          ),
          box(
            VStack(gap: 18, [
              section(
                const T('PERSONAL', size: 12, w: 800, ls: 0.12, color: kSub),
                group([
                  _Cell(label: label('Full name'), child: _input(_name)),
                  Row(children: [
                    Expanded(
                      child: _Cell(
                        right: true,
                        label: label('Date of birth'),
                        child: picker(_dob, 'k0904f3', () async {
                          final v = await dcPickDate(context, initial: _parse(_dob));
                          if (v != null) setState(() => _dob = v);
                        }),
                      ),
                    ),
                    Expanded(
                      child: _Cell(
                        label: label('Gender'),
                        child: picker(_gender, 'k726d42', () async {
                          final v = await dcPickOne(context, 'Gender', const ['Female', 'Male', 'Other', 'Prefer not to say']);
                          if (v != null) setState(() => _gender = v);
                        }),
                      ),
                    ),
                  ]),
                  _Cell(
                    bottom: false,
                    label: const Text.rich(TextSpan(children: [
                      TextSpan(text: 'Blood group '),
                      TextSpan(text: '· helps doctors in an emergency', style: TextStyle(fontWeight: FontWeight.w500, color: kMuted)),
                    ]), style: lab),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        clipBehavior: Clip.none,
                        child: Row(children: [
                          for (final b in const ['A+', 'A−', 'B+', 'B−', 'O+', 'O−', 'AB+', 'AB−']) ...[
                            Choice(b, selected: _blood == b, h: 38, radius: 12, padX: 14, onTap: () => setState(() => _blood = b)),
                            const SizedBox(width: 6),
                          ],
                        ]),
                      ),
                    ),
                  ),
                ]),
              ),
              section(
                const T('CONTACT', size: 12, w: 800, ls: 0.12, color: kSub),
                group([
                  _Cell(
                    label: label('Mobile number'),
                    note: 'Used to sign in. Contact support to change it.',
                    child: const Row(children: [
                      Expanded(child: T('+91 98765 43210', size: 16, w: 700)),
                      Pill('Verified', bg: Color(0xFFE3F1EA), fg: Color(0xFF1E6B45), size: 11, w: 800, padX: 8, icon: Sv('k4bdee8', size: 11, color: Color(0xFF1E6B45))),
                    ]),
                  ),
                  _Cell(bottom: false, label: label('Email'), note: 'Invoices and reports are sent here', child: _input(_email, kb: TextInputType.emailAddress)),
                ]),
              ),
              section(
                const Rt([R('HEALTH'), R(' · optional', w: 600, color: kMuted)], size: 12, w: 800, ls: 0.12, color: kSub),
                group([
                  Row(children: [
                    Expanded(
                      child: _Cell(
                        right: true,
                        label: label('Height'),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                          _input(_h, kb: TextInputType.number, width: 48, f: [FilteringTextInputFormatter.digitsOnly]),
                          const T('cm', size: 13, color: kMuted),
                        ]),
                      ),
                    ),
                    Expanded(
                      child: _Cell(
                        label: label('Weight'),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                          _input(_w, kb: TextInputType.number, width: 40, f: [FilteringTextInputFormatter.digitsOnly]),
                          const T('kg', size: 13, color: kMuted),
                        ]),
                      ),
                    ),
                  ]),
                  _Cell(
                    bottom: false,
                    label: label('Allergies'),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final a in _allergies)
                          Pill(a, bg: const Color(0xFFFDF1E4), fg: const Color(0xFF995800), size: 13, h: 32, padX: 12, icon: const Sv('k9839a0', size: 14, color: Color(0xFF995800))),
                        Tap(
                          scale: 0.94,
                          onTap: () async {
                            final v = await dcPickText(context, 'Allergies', 'e.g. Penicillin, Sulfa', const ['Penicillin', 'Sulfa drugs', 'Aspirin', 'Peanuts', 'None']);
                            if (v == null) return;
                            setState(() => _allergies = v.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty && e != 'None').toList());
                          },
                          child: Container(
                            height: 32,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: kChipLine, width: 1.5)),
                            child: const Row(mainAxisSize: MainAxisSize.min, children: [T('Edit', size: 13, w: 700, color: kSapphire)]),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ]),
              ),
            ]),
            t: 20,
            b: 20,
          ),
        ],
      ),
    );
  }
}

/// Onboarding step 1: tell us about you.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController(text: 'Ananya Sharma');
  final _pin = TextEditingController(text: '560034');
  String _dob = '12 Aug 1994';
  String _gender = 'Female';
  bool _agree = false;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final pinOk = _pin.text.length == 6 && _pin.text.startsWith('56');
    final ready = _name.text.trim().isNotEmpty && pinOk && _agree;
    Widget box(Widget child, {double padL = 14}) => Container(
          height: 50,
          padding: EdgeInsets.symmetric(horizontal: padL),
          decoration: BoxDecoration(color: const Color(0xFFF4F6FA), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFCCD6E4))),
          child: child,
        );
    Widget lbl(String t) => Padding(padding: const EdgeInsets.only(bottom: 6), child: T(t, size: 13, w: 700, color: const Color(0xFF33445C)));
    Widget field(TextEditingController c, {TextInputType? kb, int? max, double ls = 0}) => Material(
          type: MaterialType.transparency,
          child: TextField(
            controller: c,
            keyboardType: kb,
            maxLength: max,
            onChanged: (_) => setState(() {}),
            inputFormatters: kb == TextInputType.number ? [FilteringTextInputFormatter.digitsOnly] : null,
            cursorColor: kSapphire,
            style: ts(size: 16, w: 600, ls: ls),
            decoration: const InputDecoration.collapsed(hintText: '').copyWith(counterText: ''),
          ),
        );
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: scene(children: [
        const SoftBackdrop(centerY: 0.22),
        Positioned.fill(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.only(top: top + 28, bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: MediaQuery.sizeOf(context).height - top - 28),
              child: IntrinsicHeight(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: SizedBox(
                      height: 44,
                      child: Row(children: [
                        const Sv('k575d5d', w: 85.7, h: 28),
                        const Spacer(),
                        const T('Step 1 of 3', size: 13, w: 700, color: kBody),
                        const SizedBox(width: 10),
                        for (var i = 0; i < 3; i++) ...[
                          if (i > 0) const SizedBox(width: 4),
                          Container(width: 16, height: 5, decoration: BoxDecoration(color: i == 0 ? kSapphire : const Color(0xFFCCD6E4), borderRadius: BorderRadius.circular(5))),
                        ],
                      ]),
                    ),
                  ),
                  const SizedBox(
                    height: 170,
                    child: OverflowBox(
                      maxHeight: 220,
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: EdgeInsets.only(top: 0),
                        child: MascotFrames(['8e87d77bd9935fe9245a22fa339f1f3f.png', 'd85e4e1c6529a3622d2042204de59656.png', '3569b2ad85c2b6a29ab8c99e860d5442.png'], size: 200),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GlassSheet(
                        padding: const EdgeInsets.fromLTRB(24, 26, 24, 30),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          const T('Tell us about you', size: 26, w: 800, lh: 1.15, ls: -0.02),
                          const SizedBox(height: 6),
                          const T('Pharmacists use this to care for you safely.', size: 15, lh: 1.5, color: kBody),
                          const SizedBox(height: 18),
                          lbl('Full name'),
                          box(Center(child: field(_name))),
                          const SizedBox(height: 14),
                          Row(children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                lbl('Date of birth'),
                                Tap(
                                  scale: 0.97,
                                  onTap: () async {
                                    final v = await dcPickDate(context, initial: _parse(_dob));
                                    if (v != null) setState(() => _dob = v);
                                  },
                                  child: box(Row(children: [Expanded(child: T(_dob, size: 16, w: 600)), const Sv('k15cf13', size: 18, color: kSub)]), padL: 12),
                                ),
                              ]),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                lbl('Gender'),
                                Tap(
                                  scale: 0.97,
                                  onTap: () async {
                                    final v = await dcPickOne(context, 'Gender', const ['Female', 'Male', 'Other', 'Prefer not to say']);
                                    if (v != null) setState(() => _gender = v);
                                  },
                                  child: box(Row(children: [Expanded(child: T(_gender, size: 16, w: 600, maxLines: 1, ellipsis: true)), const Sv('k826733', size: 16, color: kSub)])),
                                ),
                              ]),
                            ),
                          ]),
                          const SizedBox(height: 14),
                          lbl('PIN code'),
                          box(Row(children: [
                            Expanded(child: field(_pin, kb: TextInputType.number, max: 6, ls: 0.06)),
                            if (pinOk) const T('Bengaluru', size: 13, w: 600, color: kBody),
                          ])),
                          const SizedBox(height: 6),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: _pin.text.length < 6
                                ? const SizedBox(height: 18)
                                : Row(key: ValueKey(pinOk), children: [
                                    Sv(pinOk ? 'k7be1dd' : 'k9839a0', size: 15, color: pinOk ? const Color(0xFF17794A) : const Color(0xFF995800)),
                                    const SizedBox(width: 6),
                                    T(pinOk ? 'We deliver to your area' : 'We don’t deliver here yet', size: 13, w: 700, color: pinOk ? const Color(0xFF17794A) : const Color(0xFF995800)),
                                  ]),
                          ),
                          const SizedBox(height: 16),
                          Tap(
                            scale: 0.99,
                            onTap: () => setState(() => _agree = !_agree),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Padding(padding: const EdgeInsets.only(top: 1), child: NCheck(value: _agree, size: 20, radius: 6, onChanged: (v) => setState(() => _agree = v))),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Rt([
                                  R('I agree to the '),
                                  R('Terms', w: 700),
                                  R(' and '),
                                  R('Privacy Policy', w: 700),
                                  R(', and consent to SarvaMed using my health information to provide care.'),
                                ], size: 13, lh: 1.5, color: Color(0xFF33445C)),
                              ),
                            ]),
                          ),
                          const Spacer(),
                          const SizedBox(height: 20),
                          PrimaryButton('Continue', trailingArrow: true, enabled: ready, onTap: () {
                            HapticFeedback.mediumImpact();
                            go(context, 'Family');
                          }),
                          const SizedBox(height: 4),
                          SizedBox(height: 44, child: Center(child: LinkButton('I\'ll do this later', onTap: () => go(context, 'Family')))),
                        ]),
                      ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
