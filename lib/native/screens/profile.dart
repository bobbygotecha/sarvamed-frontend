import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/api_exception.dart';
import '../../core/device/contacts.dart';
import '../../core/providers.dart';
import '../../features/auth/auth_controller.dart';
import '../data/family.dart';
import '../data/format.dart';
import '../kit/contact_picker.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';
import 'add_mobile.dart';
import 'member_live.dart';

/// "+91 98765 43210" from a 10-digit number.
String _phone(String m) => m.length == 10 ? '+91 ${m.substring(0, 5)} ${m.substring(5)}' : (m.isEmpty ? '' : '+91 $m');

/// A number is "Verified" only when we checked it with a code: the account
/// signed in with its mobile number, or added the number later with a code.
bool _mobileChecked(WidgetRef ref) {
  final kv = ref.read(keyValueStoreProvider);
  final method = kv.getString('last_login_method');
  return method == null || method == 'otp' || kv.getString('mobile_verified') == '1';
}

/// An email is "Verified" when Google or Apple vouched for it at sign-in.
bool _emailChecked(WidgetRef ref, String? email) {
  final m = ref.read(keyValueStoreProvider).getString('last_login_method');
  final e = (email ?? '').trim().toLowerCase();
  return (m == 'google' || m == 'apple') && e.isNotEmpty && e == (ref.read(authStateProvider).session?.email ?? '').trim().toLowerCase();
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

Widget _input(TextEditingController c, {TextInputType? kb, double? width, List<TextInputFormatter>? f, List<String>? autofill}) => SizedBox(
      width: width,
      child: Material(
        type: MaterialType.transparency,
        child: TextField(
          scrollPadding: kFieldScrollPadding,
          controller: c,
          keyboardType: kb,
          autofillHints: autofill,
          inputFormatters: f,
          cursorColor: kSapphire,
          style: ts(size: 16, w: 700),
          decoration: const InputDecoration.collapsed(hintText: ''),
        ),
      ),
    );

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _name = TextEditingController(text: 'Ananya Sharma');
  final _email = TextEditingController(text: 'ananya.sharma@gmail.com');
  bool _filled = false;
  bool _filledSelf = false;
  bool _saving = false;
  late final bool _live = !ref.read(sampleModeProvider);

  @override
  void initState() {
    super.initState();
    if (!_live) return;
    // Live: start blank and show only what the server has.
    _name.text = '';
    _email.text = '';
    _h.text = '';
    _w.text = '';
    _dob = '';
    _gender = '';
    _blood = '';
    _allergies = [];
  }

  /// Fill the form from the server once it answers (the profile and your own
  /// family entry arrive separately).
  void _fill(Me me, Member? self) {
    if (!_filled) {
      _filled = true;
      _name.text = me.name;
      _email.text = me.email ?? '';
      if (me.dateOfBirth != null) _dob = fmtDate(me.dateOfBirth!);
      if (me.gender != null && me.gender!.isNotEmpty) _gender = me.gender == 'female' ? 'Female' : (me.gender == 'male' ? 'Male' : 'Other');
    }
    if (self != null && !_filledSelf) {
      _filledSelf = true;
      if (self.bloodGroup != 'unknown') _blood = self.bloodGroup;
      _allergies = [...self.allergies];
      if (self.heightCm != null) _h.text = '${self.heightCm}';
      if (self.weightKg != null) _w.text = self.weightKg! == self.weightKg!.roundToDouble() ? '${self.weightKg!.round()}' : '${self.weightKg}';
    }
  }

  Future<void> _save() async {
    final email = _email.text.trim();
    if (email.isNotEmpty && !looksLikeEmail(email)) {
      toast(context, 'Enter a valid email address');
      return;
    }
    setState(() => _saving = true);
    try {
      final dob = parseDate(_dob);
      final gender = switch (_gender) { 'Female' => 'female', 'Male' => 'male', '' => null, _ => 'other' };
      await updateMe(ref, {
        'name': _name.text.trim(),
        if (dob != null) 'dateOfBirth': dob.toIso8601String().substring(0, 10),
        if (gender != null) 'gender': gender,
      });
      final saved = ref.read(meProvider).valueOrNull?.email ?? '';
      if (email.isNotEmpty && email != saved) await updateEmail(ref, email);
      final health = <String, Object?>{
        'name': _name.text.trim(),
        if (apiBloodGroup(_blood) != null) 'bloodGroup': apiBloodGroup(_blood),
        'allergies': _allergies,
        if ((int.tryParse(_h.text) ?? 0) > 0) 'heightCm': int.parse(_h.text),
        if ((double.tryParse(_w.text) ?? 0) > 0) 'weightKg': double.parse(_w.text),
      };
      final self = (ref.read(familyProvider).valueOrNull ?? const <Member>[]).where((m) => m.isSelf).firstOrNull;
      if (self != null) {
        await ref.read(apiClientProvider).send('PATCH', '/family-members/${self.id}', body: health);
        ref.invalidate(familyProvider);
      } else if (_live) {
        // No family entry for you yet (setup was skipped): make it now so the
        // health details are kept.
        final created = await addMember(ref, {
          'name': _name.text.trim(),
          'relation': 'self',
          if (gender != null) 'gender': gender,
          if (dob != null) 'dateOfBirth': dob.toIso8601String().substring(0, 10),
        });
        health.remove('name');
        if (health.length > 1 || _allergies.isNotEmpty) {
          await ref.read(apiClientProvider).send('PATCH', '/family-members/${created.id}', body: health);
        }
        ref.invalidate(familyProvider);
      }
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      toast(context, 'Profile saved');
      back(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        toast(context, friendlyError(e));
      }
    }
  }

  final _h = TextEditingController(text: '162');
  final _w = TextEditingController(text: '58');
  String _dob = '14 Feb 1995';
  String _gender = 'Female';
  String _blood = 'B+';
  List<String> _allergies = ['Penicillin'];

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider).valueOrNull;
    if (me != null) _fill(me, (ref.watch(familyProvider).valueOrNull ?? const <Member>[]).where((m) => m.isSelf).firstOrNull);
    final top = MediaQuery.paddingOf(context).top;
    const lab = TextStyle(fontFamily: kFont, fontFamilyFallback: kFontFallback, fontSize: 12, fontWeight: FontWeight.w700, color: kSub);
    Widget label(String t) => Text(tr(t), style: lab);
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
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: cardShadow),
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
          child: PrimaryButton('Save changes', loading: _saving, onTap: _saving ? null : _save),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Stack(children: [
              Positioned(left: 0, right: 0, top: -600, height: 601, child: Container(color: kNavyDeep)),
              Layered(
                padding: EdgeInsets.fromLTRB(20, top + 18, 20, 26),
                clipBehavior: Clip.antiAlias,
                base: const BoxDecoration(
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kNavyDeep, kNavyMid]),
                ),
                overlay: const BoxDecoration(
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
                    gradient: RadialGradient(center: Alignment(0.7, -1), radius: 1.2, colors: [kGlow, kGlow00], stops: [0, 0.6])),
                child: Stack(children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 40,
                    child: Center(
                        child: Container(
                            width: 220,
                            height: 220,
                            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kTeal14)))),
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
                            border: Border.all(color: kTeal, width: 3),
                            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kPaper, kSky]),
                            boxShadow: [sh(0, 16, 30, kBlack35)],
                          ),
                          child: Center(child: T(initials(_name.text.isEmpty ? '?' : _name.text), size: 32, w: 800, color: kSapphire)),
                        ),
                        if (!_live) Positioned(
                          right: 2,
                          bottom: 2,
                          child: Tap(
                            scale: 0.88,
                            onTap: () => pickOne(context, 'Profile photo', const ['Take photo', 'Choose from library', 'Remove photo'],
                                actionSheet: true, destructive: const {'Remove photo'}),
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration:
                                  BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: kNavyMid, width: 3)),
                              child: const Center(child: Sv('k180b96', size: 16, color: kSapphire)),
                            ),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    ListenableBuilder(
                        listenable: _name,
                        builder: (_, __) =>
                            T(_name.text.isEmpty ? 'Your name' : _name.text, size: 20, w: 800, ls: -0.015, color: Colors.white)),
                    const SizedBox(height: 2),
                    Builder(builder: (_) {
                      final me = ref.watch(meProvider).valueOrNull;
                      final self = (ref.watch(familyProvider).valueOrNull ?? const <Member>[]).where((m) => m.isSelf).firstOrNull;
                      final since = _live ? me?.createdAt : DateTime(2026, 10);
                      final abha = _live ? (self?.abhaLinked ?? false) : true;
                      if (since == null && !abha) return const SizedBox(height: 18);
                      return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        if (since != null) ...[
                          const T('Member since', size: 13, color: kOnDark),
                          T(' ${fmtMonthYear(since)}', size: 13, color: kOnDark), // i18n: keep
                        ],
                        if (since != null && abha) const T(' · ', size: 13, color: kOnDark), // i18n: keep
                        if (abha) const T('ABHA linked', size: 13, color: kOnDark),
                      ]);
                    }),
                  ]),
                ]),
              ),
            ]),
          ),
          box(
            VStack(gap: 18, [
              section(
                const Label('PERSONAL'),
                group([
                  _Cell(label: label('Full name'), child: _input(_name, autofill: const [AutofillHints.name])),
                  Row(children: [
                    Expanded(
                      child: _Cell(
                        right: true,
                        label: label('Date of birth'),
                        child: picker(_dob, 'k0904f3', () async {
                          final v = await pickDate(context, initial: parseDate(_dob));
                          if (v != null) setState(() => _dob = fmtDate(v));
                        }),
                      ),
                    ),
                    Expanded(
                      child: _Cell(
                        label: label('Gender'),
                        child: picker(_gender, 'k726d42', () async {
                          final v =
                              await pickOne(context, 'Gender', const ['Female', 'Male', 'Other', 'Prefer not to say'], subtitle: 'Some healthy ranges differ for men and women, so this keeps their reports accurate.', current: _gender);
                          if (v != null) setState(() => _gender = v);
                        }),
                      ),
                    ),
                  ]),
                  _Cell(
                    bottom: false,
                    label: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: tr('Blood group ')),
                          TextSpan(text: tr('· helps doctors in an emergency'), style: const TextStyle(fontWeight: FontWeight.w500, color: kMuted)),
                        ]),
                        style: lab),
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
                const Label('CONTACT'),
                group([
                  if (me != null && me.mobile.isEmpty)
                    // signed in with Google or Apple: no number yet
                    Tap(
                      scale: 0.98,
                      onTap: () => addMobile(context),
                      child: _Cell(
                        label: label('Mobile number'),
                        note: 'Needed to place orders. We send a code to check it.',
                        child: const Row(children: [
                          Sv('k9cd021', size: 18, color: kSapphire),
                          SizedBox(width: 10),
                          Expanded(child: T('Add and verify your number', size: 16, w: 700, color: kSapphire)),
                          Sv('k619d45', size: 18, color: kSapphire),
                        ]),
                      ),
                    )
                  else
                    _Cell(
                      label: label('Mobile number'),
                      note: !_live || _mobileChecked(ref) ? 'Used to sign in. Contact support to change it.' : 'Not checked with a code yet.',
                      child: Row(children: [
                        Expanded(child: T(_phone(_live ? (me?.mobile ?? '') : '9876543210'), size: 16, w: 700)), // i18n: keep
                        if (!_live || _mobileChecked(ref))
                          const Pill('Verified', bg: kGreenTint, fg: kGreen, size: 11, w: 800, padX: 8, icon: Sv('k4bdee8', size: 11, color: kGreen)),
                      ]),
                    ),
                  _Cell(
                      bottom: false,
                      label: label('Email'),
                      note: 'Invoices and reports are sent here',
                      child: Row(children: [
                        Expanded(child: _input(_email, kb: TextInputType.emailAddress, autofill: const [AutofillHints.email])),
                        if (_emailChecked(ref, _email.text))
                          const Pill('Verified', bg: kGreenTint, fg: kGreen, size: 11, w: 800, padX: 8, icon: Sv('k4bdee8', size: 11, color: kGreen)),
                      ])),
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
                          Pill(a,
                              bg: kAmberTint, fg: kAmber, size: 13, h: 32, padX: 12, icon: const Sv('k9839a0', size: 14, color: kAmber)),
                        Tap(
                          scale: 0.94,
                          onTap: () async {
                            final v = await pickText(context, 'Allergies', 'e.g. Penicillin, Sulfa',
                                const ['Penicillin', 'Sulfa drugs', 'Aspirin', 'Peanuts', 'None']);
                            if (v == null) return;
                            setState(
                                () => _allergies = v.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty && e != 'None').toList());
                          },
                          child: Container(
                            height: 32,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: kChipLine, width: 1.5)),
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
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _name = TextEditingController(text: 'Ananya Sharma');
  final _pin = TextEditingController(text: '560034');
  final _email = TextEditingController(text: 'ananya.sharma@gmail.com');
  String _savedEmail = '';
  // the verified mobile on the account; empty for Google and Apple sign-ins
  String _mobile = '9876543210';
  String _dob = '12 Aug 1994';
  String _gender = 'Female';
  bool _agree = true;
  late final bool _live = !ref.read(sampleModeProvider);
  bool? _serves; // the server's answer for the PIN code (live only)
  String _checked = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (!_live) return;
    // A new account starts blank; a returning one fills in what we know.
    _name.text = '';
    _pin.text = '';
    _email.text = '';
    _mobile = '';
    _dob = '';
    _gender = '';
    _loadMe();
  }

  void _loadMe() {
    ref.read(apiClientProvider).getMap('/me').then((raw) {
      final me = Me.fromJson(raw);
      if (!mounted) return;
      setState(() {
        _mobile = me.mobile;
        if (_email.text.isEmpty && (me.email ?? '').isNotEmpty) _email.text = _savedEmail = me.email!;
        if (_name.text.isEmpty) _name.text = me.name;
        if (_pin.text.isEmpty && (me.pincode ?? '').length == 6) _pin.text = me.pincode!;
        if (_dob.isEmpty && me.dateOfBirth != null) _dob = fmtDate(me.dateOfBirth!);
        if (_gender.isEmpty && me.gender != null) {
          _gender = switch (me.gender) { 'female' => 'Female', 'male' => 'Male', _ => 'Other' };
        }
      });
    }).catchError((_) {});
  }

  Future<void> _addMobile() async {
    if (!_live) return;
    if (await addMobile(context)) _loadMe();
  }

  /// Asks the server whether we deliver to this PIN code (live only).
  void _checkPin() {
    final pin = _pin.text;
    if (!_live || pin.length != 6 || pin == _checked) return;
    _checked = pin;
    _serves = null;
    ref.read(apiClientProvider).getMap('/serviceability', query: {'pincode': pin}).then((r) {
      if (mounted && _pin.text == pin) setState(() => _serves = r['serviceable'] == true);
    }).catchError((_) {});
  }

  /// Next step of sign-in: the success screen, which opens Home by itself.
  /// Adding family members is offered later, from Home.
  void _next() => GoRouter.of(context).go('/s/OnboardDone');

  /// Saves consent, the profile and your own family profile, then moves on.
  Future<void> _continue() async {
    HapticFeedback.mediumImpact();
    if (!_live) {
      _next();
      return;
    }
    final email = _email.text.trim();
    if (email.isNotEmpty && !looksLikeEmail(email)) {
      toast(context, 'Enter a valid email address');
      return;
    }
    setState(() => _saving = true);
    final api = ref.read(apiClientProvider);
    final dob = parseDate(_dob);
    final gender = switch (_gender) { 'Female' => 'female', 'Male' => 'male', '' => null, _ => 'other' };
    try {
      await api.send('POST', '/consents', body: const {
        'types': ['privacy', 'terms', 'health_data']
      });
      await updateMe(ref, {
        'name': _name.text.trim(),
        if (dob != null) 'dateOfBirth': dob.toIso8601String().substring(0, 10),
        if (gender != null) 'gender': gender,
      });
      // the PIN code becomes the profile's location (used for delivery checks)
      if (_pin.text.length == 6) {
        await api.send('PATCH', '/me', body: {
          'locationDetails': {'pincode': _pin.text}
        });
      }
      if (email.isNotEmpty && email != _savedEmail) await updateEmail(ref, email);
      final family = await api.getItems('/family-members');
      if (!family.any((m) => m['relation'] == 'self')) {
        await addMember(ref, {
          'name': _name.text.trim(),
          'relation': 'self',
          if (gender != null) 'gender': gender,
          if (dob != null) 'dateOfBirth': dob.toIso8601String().substring(0, 10),
        });
      }
      if (mounted) _next();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    _checkPin();
    final pinOk = _live ? _pin.text.length == 6 : _pin.text.length == 6 && _pin.text.startsWith('56');
    final ready = _name.text.trim().isNotEmpty && pinOk && _agree;
    Widget box(Widget child, {double padL = 14}) => Container(
          height: 50,
          padding: EdgeInsets.symmetric(horizontal: padL),
          decoration: BoxDecoration(color: kField, borderRadius: BorderRadius.circular(14), border: Border.all(color: kBorderStrong)),
          child: child,
        );
    Widget lbl(String t) => Padding(padding: const EdgeInsets.only(bottom: 6), child: T(t, size: 13, w: 700, color: kInk2));
    Widget field(TextEditingController c, {TextInputType? kb, int? max, double ls = 0, String hint = '', List<String>? autofill}) => Material(
          type: MaterialType.transparency,
          child: TextField(
            scrollPadding: kFieldScrollPadding,
            controller: c,
            keyboardType: kb,
            autofillHints: autofill,
            maxLength: max,
            onChanged: (_) => setState(() {}),
            inputFormatters: kb == TextInputType.number ? [FilteringTextInputFormatter.digitsOnly] : null,
            cursorColor: kSapphire,
            style: ts(size: 16, w: 600, ls: ls),
            decoration: InputDecoration.collapsed(hintText: hint.isEmpty ? '' : tr(hint), hintStyle: ts(size: 16, w: 500, color: kSub, ls: 0))
                .copyWith(counterText: ''),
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
                          Container(
                              width: 16,
                              height: 5,
                              decoration: BoxDecoration(color: i == 0 ? kSapphire : kBorderStrong, borderRadius: BorderRadius.circular(5))),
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
                        child: MascotFrames([
                          '8e87d77bd9935fe9245a22fa339f1f3f.png',
                          'd85e4e1c6529a3622d2042204de59656.png',
                          '3569b2ad85c2b6a29ab8c99e860d5442.png'
                        ], size: 200),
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
                        box(Center(child: field(_name, hint: 'Your full name', autofill: const [AutofillHints.name]))),
                        const SizedBox(height: 14),
                        Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              lbl('Date of birth'),
                              Tap(
                                scale: 0.97,
                                onTap: () async {
                                  final v = await pickDate(context, initial: parseDate(_dob));
                                  if (v != null) setState(() => _dob = fmtDate(v));
                                },
                                child: box(
                                    Row(children: [
                                      Expanded(child: _dob.isEmpty ? const T('Select date', size: 16, w: 500, color: kSub) : T(_dob, size: 16, w: 600)),
                                      const Sv('k15cf13', size: 18, color: kSub)
                                    ]),
                                    padL: 12),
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
                                  final v = await pickOne(context, 'Gender', const ['Female', 'Male', 'Other', 'Prefer not to say'], subtitle: 'Some healthy ranges differ for men and women, so this keeps their reports accurate.',
                                      current: _gender);
                                  if (v != null) setState(() => _gender = v);
                                },
                                child: box(Row(children: [
                                  Expanded(
                                      child: _gender.isEmpty
                                          ? const T('Select', size: 16, w: 500, color: kSub, maxLines: 1)
                                          : T(_gender, size: 16, w: 600, maxLines: 1, ellipsis: true)),
                                  const Sv('k826733', size: 16, color: kSub)
                                ])),
                              ),
                            ]),
                          ),
                        ]),
                        const SizedBox(height: 14),
                        lbl('PIN code'),
                        box(Row(children: [
                          Expanded(child: field(_pin, kb: TextInputType.number, max: 6, ls: 0.06, hint: '6-digit PIN code', autofill: const [AutofillHints.postalCode])),
                          if (pinOk && !_live) const T('Bengaluru', size: 13, w: 600, color: kBody),
                        ])),
                        const SizedBox(height: 6),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: _pin.text.length < 6 || (_live && _serves == null)
                              ? const SizedBox(height: 18)
                              : Builder(builder: (_) {
                                  final ok = _live ? _serves == true : pinOk;
                                  return Row(key: ValueKey(ok), children: [
                                    Sv(ok ? 'k7be1dd' : 'k9839a0', size: 15, color: ok ? kGreen : kAmber),
                                    const SizedBox(width: 6),
                                    T(ok ? 'We deliver to your area' : 'We don’t deliver here yet',
                                        size: 13, w: 700, color: ok ? kGreen : kAmber),
                                  ]);
                                }),
                        ),
                        const SizedBox(height: 8),
                        lbl('Mobile number'),
                        if (_mobile.isEmpty)
                          Tap(
                            scale: 0.97,
                            onTap: _addMobile,
                            child: box(const Row(children: [
                              Sv('k9cd021', size: 18, color: kSapphire),
                              SizedBox(width: 10),
                              Expanded(child: T('Add and verify your number', size: 16, w: 700, color: kSapphire)),
                              Sv('k619d45', size: 18, color: kSapphire),
                            ])),
                          )
                        else
                          box(Row(children: [
                            Expanded(child: T(_phone(_mobile), size: 16, w: 600)), // i18n: keep
                            if (!_live || _mobileChecked(ref))
                              const Pill('Verified', bg: kGreenTint, fg: kGreen, size: 11, w: 800, padX: 8, icon: Sv('k4bdee8', size: 11, color: kGreen)),
                          ])),
                        const SizedBox(height: 14),
                        const Padding(
                          padding: EdgeInsets.only(bottom: 6),
                          child: Rt([R('Email'), R(' · optional', w: 500, color: kSub)], size: 13, w: 700, color: kInk2),
                        ),
                        box(Row(children: [
                          Expanded(child: Center(child: field(_email, kb: TextInputType.emailAddress, hint: 'you@example.com', autofill: const [AutofillHints.email]))),
                          if (_emailChecked(ref, _email.text))
                            const Pill('Verified', bg: kGreenTint, fg: kGreen, size: 11, w: 800, padX: 8, icon: Sv('k4bdee8', size: 11, color: kGreen)),
                        ])),
                        const SizedBox(height: 20),
                        Tap(
                          scale: 0.99,
                          onTap: () => setState(() => _agree = !_agree),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: NCheck(value: _agree, size: 20, radius: 6, onChanged: (v) => setState(() => _agree = v))),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Rt([
                                R('I agree to the '),
                                R('Terms', w: 700),
                                R(' and '),
                                R('Privacy Policy', w: 700),
                                R(', and consent to SarvaMed using my health information to provide care.'),
                              ], size: 13, lh: 1.5, color: kInk2),
                            ),
                          ]),
                        ),
                        const Spacer(),
                        const SizedBox(height: 20),
                        PrimaryButton('Continue', trailingArrow: true, enabled: ready, loading: _saving, onTap: _continue),
                        const SizedBox(height: 4),
                        SizedBox(height: 44, child: Center(child: LinkButton('I\'ll do this later', onTap: _next))),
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

Widget _group(List<Widget> cells) => Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: cardShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells),
    );

const _lab = TextStyle(fontFamily: kFont, fontFamilyFallback: kFontFallback, fontSize: 12, fontWeight: FontWeight.w700, color: kSub);

Widget _labOpt(String a, String b) => Text.rich(
      TextSpan(children: [TextSpan(text: tr(a)), TextSpan(text: tr(b), style: const TextStyle(fontWeight: FontWeight.w500, color: kMuted))]),
      style: _lab,
    );

class AddMemberScreen extends ConsumerStatefulWidget {
  const AddMemberScreen({super.key, this.relation});

  /// Starts the form on this relation (Mother, Father, Spouse, Child, Sibling, Other).
  final String? relation;

  @override
  ConsumerState<AddMemberScreen> createState() => _AddMemberScreenState();
}

class _AddMemberScreenState extends ConsumerState<AddMemberScreen> {
  bool _saving = false;

  Future<void> _add() async {
    setState(() => _saving = true);
    final dob = _dob == null ? null : parseDate(_dob!);
    try {
      await addMember(ref, {
        'name': _name.text.trim(),
        'relation': switch (_rel) { 'Mother' => 'mother', 'Father' => 'father', 'Spouse' => 'spouse', 'Child' => 'child', _ => 'other' },
        if (_gender != null) 'gender': _gender!.toLowerCase(),
        if (dob != null) 'dateOfBirth': dob.toIso8601String().substring(0, 10),
        if (apiBloodGroup(_blood) != null) 'bloodGroup': apiBloodGroup(_blood),
        if (_allergies != null)
          'allergies': [
            for (final a in _allergies!.split(','))
              if (a.trim().isNotEmpty) a.trim()
          ],
      });
      HapticFeedback.heavyImpact();
      if (!mounted) return;
      toast(context, '${_name.text.trim().split(' ').first} added to your family');
      back(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        toast(context, friendlyError(e));
      }
    }
  }

  final _name = TextEditingController();
  final _phone = TextEditingController();
  late String _rel = widget.relation ?? 'Mother';
  bool _fromContact = false;

  @override
  void initState() {
    super.initState();
    // Offer contacts straight away; if the person says no, the form is here.
    if (!motionOff) WidgetsBinding.instance.addPostFrameCallback((_) => _fromContacts(auto: true));
  }

  Future<void> _fromContacts({bool auto = false}) async {
    List<PhoneContact>? contacts;
    try {
      contacts = await readContacts();
    } catch (_) {
      contacts = null;
    }
    if (!mounted) return;
    if (contacts == null) {
      if (!auto) toast(context, 'Allow contacts in Settings to pick from them');
      return;
    }
    if (contacts.isEmpty) {
      if (!auto) toast(context, 'No contacts on this phone yet');
      return;
    }
    final c = await pickContact(context, contacts);
    if (c == null || !mounted) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _fromContact = true;
      _name.text = c.name;
      final m = c.mobile;
      if (m != null && m.length == 10) _phone.text = '${m.substring(0, 5)} ${m.substring(5)}';
      if (c.birthday != null) _dob = fmtDate(c.birthday!);
    });
  }

  String? _dob;
  String? _gender;
  String? _blood;
  String? _allergies;
  bool _ok = false;

  @override
  Widget build(BuildContext context) {
    final ready = _name.text.trim().isNotEmpty && _ok;
    Widget picker(String? v, String icon, VoidCallback onTap) => Tap(
          scale: 0.98,
          onTap: onTap,
          child: Row(children: [
            Expanded(child: T(v ?? 'Select', size: 16, w: v == null ? 600 : 700, color: v == null ? kFaint : kInk)),
            Sv(icon, size: 17, color: kSub),
          ]),
        );
    Widget section(String t, Widget b) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(4, 0, 0, 8), child: T(t, size: 12, w: 800, ls: 0.12, color: kSub)),
          b,
        ]);
    final initials = _name.text.trim().isEmpty
        ? '+'
        : _name.text.trim().split(' ').where((e) => e.isNotEmpty).map((e) => e[0]).take(2).join().toUpperCase();
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: NScreen(
        headerHeight: 84,
        header: const TopBar(title: 'Add a family member', titleSize: 19, sub: 'Order and set reminders for them'),
        bottom: BottomBar(
          child: PrimaryButton('Add to family', enabled: ready, loading: _saving, onTap: _saving ? null : _add),
        ),
        slivers: [
          box(
            VStack(gap: 18, [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: kTealLine),
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kTealTint, kPaper]),
                ),
                child: Row(children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Container(
                      key: ValueKey(initials),
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [sh(0, 4, 12, kInk08)]),
                      child: Center(child: T(initials, size: 19, w: 800, color: kSapphire)),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T(_name.text.trim().isEmpty ? 'New family member' : _name.text.trim(), size: 16, w: 800, maxLines: 1, ellipsis: true),
                      T(_fromContact ? '$_rel · from your contacts' : _rel, size: 13, color: kBody),
                    ]),
                  ),
                ]),
              ),
              Tap(
                scale: 0.98,
                onTap: _fromContacts,
                child: LiquidGlass(height: 52, radius: 16, padding: const EdgeInsets.symmetric(horizontal: 16), child: const Row(children: [
                    Icon(Icons.contacts_rounded, size: 20, color: kSapphire),
                    SizedBox(width: 12),
                    Expanded(child: T('Choose from contacts', size: 15, w: 700, color: kSapphire)),
                    Sv('k2f45b7', size: 16, color: kSapphire),
                  ])),
              ),
              section(
                'RELATIONSHIP',
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final r in const ['Mother', 'Father', 'Spouse', 'Child', 'Sibling', 'Other'])
                    Choice(r, selected: _rel == r, onTap: () => setState(() => _rel = r)),
                ]),
              ),
              section(
                'ABOUT THEM',
                _group([
                  _Cell(
                    label: Text(tr('Full name'), style: _lab),
                    child: Material(
                      type: MaterialType.transparency,
                      child: TextField(
                        scrollPadding: kFieldScrollPadding,
                        controller: _name,
                        onChanged: (_) => setState(() {}),
                        textCapitalization: TextCapitalization.words,
                        cursorColor: kSapphire,
                        style: ts(size: 16, w: 700),
                        decoration: InputDecoration.collapsed(hintText: tr('As on their ID'), hintStyle: ts(size: 16, w: 600, color: kFaint)),
                      ),
                    ),
                  ),
                  Row(children: [
                    Expanded(
                      child: _Cell(
                        right: true,
                        label: Text(tr('Date of birth'), style: _lab),
                        child: picker(_dob, 'k0904f3', () async {
                          final v = await pickDate(context, initial: _dob == null ? DateTime(1965, 6, 15) : parseDate(_dob!));
                          if (v != null) setState(() => _dob = fmtDate(v));
                        }),
                      ),
                    ),
                    Expanded(
                      child: _Cell(
                        label: Text(tr('Gender'), style: _lab),
                        child: picker(_gender, 'k726d42', () async {
                          final v =
                              await pickOne(context, 'Gender', const ['Female', 'Male', 'Other', 'Prefer not to say'], subtitle: 'Some healthy ranges differ for men and women, so this keeps their reports accurate.', current: _gender);
                          if (v != null) setState(() => _gender = v);
                        }),
                      ),
                    ),
                  ]),
                  _Cell(
                    bottom: false,
                    label: _labOpt('Mobile number', ' · optional'),
                    note: 'We’ll send them dose reminders too',
                    child: Material(
                      type: MaterialType.transparency,
                      child: TextField(
                        scrollPadding: kFieldScrollPadding,
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')), LengthLimitingTextInputFormatter(11)],
                        cursorColor: kSapphire,
                        style: ts(size: 16, w: 700),
                        decoration: InputDecoration.collapsed(hintText: '98765 43210', hintStyle: ts(size: 16, w: 600, color: kFaint)),
                      ),
                    ),
                  ),
                ]),
              ),
              section(
                'HEALTH',
                _group([
                  _Cell(
                    label: _labOpt('Blood group', ' · optional'),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        physics: const BouncingScrollPhysics(),
                        child: Row(children: [
                          for (final b in const ['A+', 'A−', 'B+', 'B−', 'O+', 'O−', 'AB+', 'AB−', 'Don’t know']) ...[
                            Choice(b, selected: _blood == b, h: 38, radius: 12, padX: 14, onTap: () => setState(() => _blood = b)),
                            const SizedBox(width: 6),
                          ],
                        ]),
                      ),
                    ),
                  ),
                  _Cell(
                    bottom: false,
                    label: _labOpt('Allergies', ' · pharmacists check these on every order'),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Tap(
                        scale: 0.98,
                        onTap: () async {
                          final v = await pickText(context, 'Allergies', 'Medicines, food or anything else',
                              const ['Penicillin', 'Sulfa drugs', 'Aspirin', 'Peanuts', 'Dust', 'Lactose']);
                          if (v != null) setState(() => _allergies = v.isEmpty ? null : v);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                              color: kBgSoft, borderRadius: BorderRadius.circular(14), border: Border.all(color: kDash, width: 1.5)),
                          child: Row(children: [
                            IconTile('k9839a0', size: 38, tone: Tone.amber),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                T(_allergies ?? 'Add allergies', size: 15, w: 700),
                                T(_allergies == null ? 'Medicines, food or anything else' : 'Tap to change', size: 12, color: kSub),
                              ]),
                            ),
                            Container(
                              width: 30,
                              height: 30,
                              decoration: const BoxDecoration(shape: BoxShape.circle, color: kSapphire),
                              child: const Center(child: Sv('k05da55', size: 14, color: Colors.white)),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
              Tap(
                scale: 0.99,
                onTap: () => setState(() => _ok = !_ok),
                child: Card2(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    NCheck(value: _ok, size: 24, radius: 8, onChanged: (v) => setState(() => _ok = v)),
                    const SizedBox(width: 12),
                    const Expanded(
                        child: T('I have their permission to manage their medicines and health records on SarvaMed.',
                            size: 13, lh: 1.5, color: kInk2)),
                  ]),
                ),
              ),
            ]),
            t: 4,
            b: 20,
          ),
        ],
      ),
    );
  }
}

class MemberProfileScreen extends ConsumerWidget {
  const MemberProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(sampleModeProvider)) return const MemberLive();
    final top = MediaQuery.paddingOf(context).top;
    const card = cardShadow;
    Widget stat(String v, String l) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(color: kWhite08, borderRadius: BorderRadius.circular(14), border: Border.all(color: kWhite12)),
            child: Column(children: [T(v, size: 17, w: 800, color: Colors.white), T(l, size: 11, color: kOnDark)]),
          ),
        );
    Widget med(String n, String s, {bool warn = false, bool line = true}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: line ? const Border(top: BorderSide(color: kLine)) : null),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(12)),
              child: const Center(child: Sv('k10f0a7', size: 22)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(n, size: 15, w: 700),
                T(s, size: 13, w: warn ? 700 : 400, color: warn ? kAmber : kSub),
              ]),
            ),
          ]),
        );
    Widget info(String icon, String k, Widget v, {bool line = true, Color bg = kBlueTint, Color fg = kSapphire, VoidCallback? onTap}) {
      final row = Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: line ? const Border(top: BorderSide(color: kLine)) : null),
        child: Row(children: [
          IconTile(icon, bg: bg, fg: fg),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [T(k, size: 12, w: 700, color: kSub), v])),
          if (onTap != null) const Sv('k7d348b', size: 18, color: kMuted),
        ]),
      );
      return onTap == null ? row : Tap(scale: 0.99, onTap: onTap, child: row);
    }

    return NScreen(
      underStatusBar: true,
      darkTop: true,
      slivers: [
        SliverToBoxAdapter(
          child: Stack(children: [
            Positioned(left: 0, right: 0, top: -600, height: 601, child: Container(color: kNavyMid)),
            Layered(
              padding: EdgeInsets.fromLTRB(20, top + 18, 20, 26),
              base: const BoxDecoration(
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                gradient: LinearGradient(begin: Alignment(-0.4, -1), end: Alignment(0.4, 1), colors: [kNavyMid, kNavy]),
              ),
              overlay: const BoxDecoration(
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                gradient: RadialGradient(center: Alignment(0.8, -1), radius: 1.1, colors: [kGlow, kGlow00], stops: [0, 0.7]),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  BackSquare(dark: true, onTap: () => back(context)),
                  const Spacer(),
                  Tap(
                    scale: 0.94,
                    onTap: () => go(context, 'AddMember'),
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration:
                          BoxDecoration(color: kWhite10, borderRadius: BorderRadius.circular(14), border: Border.all(color: kWhite16)),
                      child: const Row(children: [
                        Sv('k0b3484', size: 16, color: Colors.white),
                        SizedBox(width: 6),
                        T('Edit', size: 14, w: 700, color: Colors.white)
                      ]),
                    ),
                  ),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: kSky, border: Border.all(color: kTeal, width: 3)),
                    child: const Center(child: T('RS', size: 24, w: 800, color: kSapphire)),
                  ),
                  const SizedBox(width: 16),
                  const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T('Rajesh Sharma', size: 24, w: 800, color: Colors.white),
                    SizedBox(height: 2),
                    T('Papa · 62 years · Male', size: 14, color: kOnDark),
                  ]),
                ]),
                const SizedBox(height: 18),
                Row(children: [
                  stat('B+', 'blood group'),
                  const SizedBox(width: 8),
                  stat('3', 'medicines'),
                  const SizedBox(width: 8),
                  stat('6', 'records')
                ]),
              ]),
            ),
          ]),
        ),
        box(
          VStack(gap: 16, [
            Card2(
              shadow: card,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const T('Health', size: 16, w: 800),
                const SizedBox(height: 10),
                const Wrap(spacing: 8, runSpacing: 8, children: [
                  Pill('Hypertension', w: 800, padX: 9),
                  Pill('Type 2 diabetes', w: 800, padX: 9),
                  Pill('High cholesterol', w: 800, padX: 9),
                ]),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(color: kRedTint, borderRadius: BorderRadius.circular(14)),
                  child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Sv('k6d9ba8', size: 18, color: kRed),
                    SizedBox(width: 10),
                    Expanded(
                        child: Rt([R('Allergic to sulfa drugs. ', w: 700), R('Pharmacists see this on every order.')],
                            size: 13, lh: 1.45, color: Color(0xFF5C2323))),
                  ]),
                ),
              ]),
            ),
            Card2(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              shadow: card,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(children: [
                    const Expanded(child: T('Current medicines', size: 16, w: 800)),
                    LinkButton('Refill', size: 14, color: kInk, onTap: () => go(context, 'Refill')),
                  ]),
                ),
                med('Telmisartan 40 mg', 'Morning · refill in 3 days', warn: true, line: false),
                med('Metformin 500 mg', 'Morning and night'),
                med('Atorvastatin 10 mg', 'Night'),
              ]),
            ),
            Card2(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              shadow: card,
              child: Column(children: [
                info('k563048', 'FAMILY DOCTOR', const T('Dr. Meera Rao, Sunrise Clinic', size: 15, w: 700), line: false),
                info('k011c5f', 'EMERGENCY CONTACT', const T('Ananya (you) · +91 98765 43210', size: 15, w: 700)),
                info('kaa5704', 'DELIVERS TO', const T('Papa’s house · Jayanagar 4th Block', size: 15, w: 700)),
                info(
                  'k1e95e6',
                  'ABHA HEALTH ID',
                  Row(children: [
                    const T('Not linked yet · ', size: 15, w: 700),
                    Tap(onTap: () => go(context, 'ABHA'), child: const T('Link now', size: 15, w: 800, color: kSapphire)),
                  ]),
                ),
                info('k0acf1c', 'EMERGENCY CARD', const T('Blood group, allergies and contacts', size: 15, w: 700),
                    bg: kRedTint, fg: kRed, onTap: () => go(context, 'EmergencyCard')),
                info('k4da952', 'DOCTOR VISIT', const T('Results, medicines and questions on one page', size: 15, w: 700),
                    onTap: () => go(context, 'VisitPrep')),
              ]),
            ),
            Row(children: [
              Expanded(
                  child: SecondaryButton('Records',
                      icon: const Sv('k4da952', size: 17, color: kSapphire), onTap: () => go(context, 'Records'))),
              const SizedBox(width: 10),
              Expanded(
                  child: SecondaryButton('Consult',
                      icon: const Sv('k201a36', size: 17, color: kSapphire), onTap: () => go(context, 'DocProfile'))),
            ]),
          ]),
          t: 20,
          b: 20,
        ),
      ],
    );
  }
}
