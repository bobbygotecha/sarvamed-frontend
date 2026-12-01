import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../kit/actions.dart';
import '../kit/kit.dart';
import '../nav.dart';

class AbhaScreen extends StatefulWidget {
  const AbhaScreen({super.key});

  @override
  State<AbhaScreen> createState() => _AbhaScreenState();
}

class _AbhaScreenState extends State<AbhaScreen> {
  final _num = TextEditingController(text: '91-7342-1180-4456');
  bool _sent = false;
  final _otp = TextEditingController();

  bool get _valid => _num.text.replaceAll('-', '').length == 14;

  String _fmt(String d) {
    final b = StringBuffer();
    for (var i = 0; i < d.length && i < 14; i++) {
      if (i == 2 || i == 6 || i == 10) b.write('-');
      b.write(d[i]);
    }
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final masked = _valid ? '${_num.text.substring(0, 3)}XXXX-XXXX-${_num.text.substring(13)}' : '91-XXXX-XXXX-XXXX';
    Widget point(String icon, String t, String s) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconTile(icon, size: 36, iconSize: 18),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [T(t, size: 14, w: 800), const SizedBox(height: 2), T(s, size: 13, lh: 1.45, color: kSub)])),
        ]);
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: NScreen(
        headerHeight: 90,
        header: const TopBar(title: 'Link ABHA health ID', titleSize: 20, sub: 'For Papa · Rajesh Sharma'),
        bottom: BottomBar(
          child: PrimaryButton(_sent ? 'Verify and link' : 'Send code', enabled: _sent ? _otp.text.length == 6 : _valid, onTap: () {
            HapticFeedback.mediumImpact();
            if (!_sent) {
              setState(() => _sent = true);
              toast(context, 'Code sent to the mobile linked with this ABHA');
            } else {
              HapticFeedback.heavyImpact();
              toast(context, 'ABHA linked for Papa');
              back(context);
            }
          }),
        ),
        slivers: [
          box(
            VStack(gap: 18, [
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(begin: Alignment(-0.5, -1), end: Alignment(0.5, 1), colors: [kSapphire, kNavy]),
                  boxShadow: [sh(0, 18, 36, const Color(0x3310243E))],
                ),
                child: Stack(children: [
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                          gradient:
                              RadialGradient(center: Alignment(1, -1), radius: 1.2, colors: [kAzure, Color(0x002C5A97)], stops: [0, 0.6])),
                    ),
                  ),
                  const Positioned(left: 0, top: -10, child: Sv('k2fb2c2', size: 220)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 148, 18, 18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Label('AYUSHMAN BHARAT HEALTH ACCOUNT', size: 11, ls: 0.12, color: kTeal),
                      const SizedBox(height: 18),
                      const T('ABHA number', size: 12, color: Color(0xB3FFFFFF)),
                      const SizedBox(height: 2),
                      AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: T(masked, key: ValueKey(masked), size: 22, w: 800, ls: 0.04, color: Colors.white)),
                      const SizedBox(height: 14),
                      const Row(children: [
                        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          T('Name', size: 11, color: Color(0x99FFFFFF)),
                          T('Rajesh Sharma', size: 13, color: Colors.white),
                        ]),
                        Spacer(),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          T('ABHA address', size: 11, color: Color(0x99FFFFFF)),
                          T('rajesh.sharma@abdm', size: 13, color: Colors.white),
                        ]),
                      ]),
                    ]),
                  ),
                ]),
              ),
              Card2(
                child: VStack(gap: 14, [
                  point('kb5387b', 'Reports arrive on their own', 'Lab and hospital reports come straight into Papa’s records.'),
                  point('k329e15', 'Shared only with consent',
                      'Doctors see records only when you approve, and only for as long as you allow.'),
                  point('k033d75', 'One ID across India', 'Works at any ABDM-registered hospital, lab or pharmacy.'),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const T('PAPA’S ABHA NUMBER', size: 12, w: 800, ls: 0.1, color: kSub),
                const SizedBox(height: 6),
                _box(TextField(
                  controller: _num,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    TextInputFormatter.withFunction((o, n) {
                      final t = _fmt(n.text);
                      return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
                    }),
                  ],
                  onChanged: (_) => setState(() => _sent = false),
                  cursorColor: kSapphire,
                  style: ts(size: 18, w: 700, ls: 0.04),
                  decoration: InputDecoration.collapsed(hintText: '14-digit number', hintStyle: ts(size: 18, w: 600, color: kMuted)),
                )),
              ]),
              AnimatedSize(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                child: !_sent
                    ? const SizedBox(width: double.infinity)
                    : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        const T('6-DIGIT CODE', size: 12, w: 800, ls: 0.1, color: kSub),
                        const SizedBox(height: 6),
                        _box(TextField(
                          controller: _otp,
                          autofocus: true,
                          keyboardType: TextInputType.number,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                          onChanged: (_) => setState(() {}),
                          cursorColor: kSapphire,
                          style: ts(size: 20, w: 800, ls: 0.4),
                          decoration: InputDecoration.collapsed(hintText: '• • • • • •', hintStyle: ts(size: 20, color: kMuted)),
                        )),
                      ]),
              ),
              Wrap(children: [
                const T('Don’t have one? ', size: 13, color: kSub),
                Tap(
                    onTap: () => toast(context, 'Opening ABHA creation with Aadhaar…'),
                    child: const T('Create it with Aadhaar', size: 13, w: 700, color: kSapphire)),
                const T(' in 2 minutes.', size: 13, color: kSub),
              ]),
            ]),
            t: 4,
            b: 20,
          ),
        ],
      ),
    );
  }

  Widget _box(Widget field) => Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kChipLine)),
        child: Material(type: MaterialType.transparency, child: field),
      );
}

class EmergencyCardScreen extends StatefulWidget {
  const EmergencyCardScreen({super.key});

  @override
  State<EmergencyCardScreen> createState() => _EmergencyCardScreenState();
}

class _EmergencyCardScreenState extends State<EmergencyCardScreen> {
  bool _lock = true;

  @override
  Widget build(BuildContext context) {
    Widget sec(String t, Widget c) => Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFF0E3E2)))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            T(t, size: 11, w: 800, ls: 0.1, color: const Color(0xFF8A6F6D)),
            const SizedBox(height: 4),
            c,
          ]),
        );
    Widget contact(String n, String r, String num) => Tap(
          scale: 0.98,
          onTap: () => call(num.replaceAll(' ', '')),
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: kRedTint),
              child: const Center(child: Sv('k9cd021', size: 16, color: kRed)),
            ),
            const SizedBox(width: 10),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [T(n, size: 14, w: 800), T('$r · $num', size: 13, color: kSub)])),
          ]),
        );
    const text =
        'EMERGENCY MEDICAL INFO\nRajesh Sharma, 62, Male, Blood B+\nAllergic to: Sulfa drugs\nConditions: Hypertension, Type 2 diabetes, High cholesterol\nMedicines: Telmisartan 40 mg, Metformin 500 mg, Atorvastatin 10 mg\nContacts: Ananya +91 98765 43210, Sunita +91 98450 11872\nDoctor: Dr. Meera Rao +91 80 4123 9900';
    return NScreen(
      headerHeight: 90,
      header: const TopBar(title: 'Emergency card', titleSize: 20, sub: 'What first responders need to know'),
      bottom: BottomBar(
        child:
            PrimaryButton('Call ambulance · 108', color: kRed, icon: const Sv('kb37874', size: 19, color: Colors.white), onTap: () async {
          final ok = await confirm(context, 'Call 108?', 'This calls the national ambulance service.', ok: 'Call');
          if (ok) call('108');
        }),
      ),
      slivers: [
        box(
          VStack(gap: 16, [
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: [sh(0, 18, 40, const Color(0x1F10243E))]),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment(-0.6, -1),
                        end: Alignment(0.6, 1),
                        colors: [Color(0xFFD2544D), kRed, Color(0xFF9E2E29)],
                        stops: [0, 0.55, 1]),
                  ),
                  child: Row(children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x33FFFFFF)),
                      child: const Center(child: T('RS', size: 17, w: 800, color: Colors.white)),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        T('EMERGENCY MEDICAL INFO', size: 11, w: 800, ls: 0.12, color: Color(0xD9FFFFFF)),
                        SizedBox(height: 2),
                        T('Rajesh Sharma', size: 19, w: 800, color: Colors.white),
                        T('62 years · Male · 72 kg', size: 13, color: Color(0xE6FFFFFF)),
                      ]),
                    ),
                    const Column(
                        children: [T('B+', size: 26, w: 800, lh: 1, color: Colors.white), T('Blood', size: 11, color: Color(0xD9FFFFFF))]),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    sec(
                        'ALLERGIES',
                        const Align(
                            alignment: Alignment.centerLeft,
                            child:
                                Pill('Sulfa drugs', bg: kRedTint, fg: kRed, size: 13, h: 28, icon: Sv('k0a5a2d', size: 14, color: kRed)))),
                    sec(
                      'CONDITIONS',
                      const Wrap(spacing: 6, runSpacing: 6, children: [
                        Pill('Hypertension', bg: kBg, fg: kInk, size: 13, h: 28),
                        Pill('Type 2 diabetes', bg: kBg, fg: kInk, size: 13, h: 28),
                        Pill('High cholesterol', bg: kBg, fg: kInk, size: 13, h: 28),
                      ]),
                    ),
                    sec(
                        'CURRENT MEDICINES',
                        const T('Telmisartan 40 mg · morning\nMetformin 500 mg · morning and night\nAtorvastatin 10 mg · night',
                            size: 14, lh: 1.7, w: 600)),
                    sec(
                      'EMERGENCY CONTACTS',
                      VStack(
                          gap: 8,
                          [contact('Ananya Sharma', 'Daughter', '+91 98765 43210'), contact('Sunita Sharma', 'Wife', '+91 98450 11872')]),
                    ),
                    sec('DOCTOR', const T('Dr. Meera Rao, Sunrise Clinic · +91 80 4123 9900', size: 14, w: 600)),
                  ]),
                ),
              ]),
            ),
            Card2(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(children: [
                IconTile('k1276e9'),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T('Show on lock screen', size: 15, w: 800),
                    T('Anyone can see this from Papa’s phone without unlocking it', size: 13, lh: 1.4, color: kSub),
                  ]),
                ),
                const SizedBox(width: 8),
                NSwitch(value: _lock, onChanged: (v) => setState(() => _lock = v)),
              ]),
            ),
            Row(children: [
              Expanded(
                  child: Builder(
                      builder: (c) => SecondaryButton('Share card',
                          icon: const Sv('k060268', size: 17, color: kSapphire), onTap: () => shareText(c, text)))),
              const SizedBox(width: 10),
              Expanded(
                  child: SecondaryButton('Save PDF',
                      icon: const Sv('kb5387b', size: 17, color: kSapphire), onTap: () => toast(context, 'Emergency card saved to Files'))),
            ]),
          ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }
}
