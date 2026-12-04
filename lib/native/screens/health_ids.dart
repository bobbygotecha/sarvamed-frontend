import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/providers.dart';
import '../data/emergency.dart';
import '../data/family.dart';
import '../kit/actions.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../share/emergency_share.dart';
import '../share/share_files.dart';
import '../nav.dart';

class AbhaScreen extends ConsumerStatefulWidget {
  const AbhaScreen({super.key});

  @override
  ConsumerState<AbhaScreen> createState() => _AbhaScreenState();
}

class _AbhaScreenState extends ConsumerState<AbhaScreen> {
  final _num = TextEditingController();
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
    if (!ref.watch(sampleModeProvider)) return const _AbhaLive();
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    final who = family.where((m) => m.relation == 'father').firstOrNull ?? family.firstOrNull;
    final name = who?.name ?? '';
    final short = who == null ? 'them' : (who.isSelf ? 'you' : who.short);
    final whose = who == null ? 'Their' : (who.isSelf ? 'Your' : '${who.short}’s');
    final handle =
        name.isEmpty ? '—' : '${name.toLowerCase().replaceAll(RegExp(r'[^a-z ]'), '').trim().replaceAll(RegExp(r'\s+'), '.')}@abdm';
    final digits = _num.text.replaceAll('-', '');
    final masked = _valid ? '${_num.text.substring(0, 3)}XXXX-XXXX-${_num.text.substring(13)}' : _fmt(digits.padRight(14, '•'));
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
        header: TopBar(title: 'Link ABHA health ID', titleSize: 20, sub: who == null ? null : 'For ${who.short} · $name'),
        bottom: BottomBar(
          child: PrimaryButton(_sent ? 'Verify and link' : 'Send code', enabled: _sent ? _otp.text.length == 6 : _valid, onTap: () {
            HapticFeedback.mediumImpact();
            if (!_sent) {
              setState(() => _sent = true);
              toast(context, 'Code sent to the mobile linked with this ABHA');
            } else {
              HapticFeedback.heavyImpact();
              toast(context, 'ABHA linked for $short');
              back(context);
            }
          }),
        ),
        slivers: [
          box(
            VStack(gap: 18, [
              _AbhaCard(number: masked, name: name.isEmpty ? '—' : name, handle: handle, linked: false),
              Card2(
                child: VStack(gap: 14, [
                  point('kb5387b', 'Reports arrive on their own',
                      'Lab and hospital reports come straight into ${whose == 'Your' ? 'your' : whose} records.'),
                  point('k329e15', 'Shared only with consent',
                      'Doctors see records only when you approve, and only for as long as you allow.'),
                  point('k033d75', 'One ID across India', 'Works at any ABDM-registered hospital, lab or pharmacy.'),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Label('${whose.toUpperCase()} ABHA NUMBER'),
                const SizedBox(height: 6),
                _box(TextField(
                  scrollPadding: kFieldScrollPadding,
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
                  decoration: InputDecoration.collapsed(hintText: tr('14-digit number'), hintStyle: ts(size: 18, w: 600, color: kMuted)),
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
                          scrollPadding: kFieldScrollPadding,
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

/// Linking ABHA on the live server: by the mobile number or Aadhaar linked
/// to the ABHA, with a one-time code. Shows the card once linked.
class _AbhaLive extends ConsumerStatefulWidget {
  const _AbhaLive();

  @override
  ConsumerState<_AbhaLive> createState() => _AbhaLiveState();
}

class _AbhaLiveState extends ConsumerState<_AbhaLive> {
  final _value = TextEditingController();
  final _otp = TextEditingController();
  String _method = 'mobile';
  String? _txn;
  bool _busy = false;
  int? _memberId;

  @override
  void initState() {
    super.initState();
    _memberId = profileMemberId;
  }

  @override
  void dispose() {
    _value.dispose();
    _otp.dispose();
    super.dispose();
  }

  bool get _valid => _value.text.length == (_method == 'mobile' ? 10 : 12);

  Future<void> _go(Member who) async {
    setState(() => _busy = true);
    final api = ref.read(apiClientProvider);
    try {
      if (_txn == null) {
        final r = await api.send('POST', '/abha/otp',
            body: {'familyMemberId': who.id, 'purpose': 'link', 'method': _method, 'value': _value.text}) as Map;
        _txn = '${r['txnId']}';
        if (mounted) toast(context, 'Code sent to the mobile linked with this ABHA');
      } else {
        await api.send('POST', '/abha/verify', body: {'txnId': _txn, 'otp': _otp.text});
        ref.invalidate(abhaLinksProvider);
        HapticFeedback.heavyImpact();
        if (mounted) toast(context, who.isSelf ? 'ABHA linked' : 'ABHA linked for ${who.short}');
        _txn = null;
        _otp.clear();
        _value.clear();
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _unlink(Member who, Map<String, dynamic> link) async {
    final ok = await confirm(context, 'Unlink ABHA?', 'New reports won’t arrive on their own until you link it again.',
        ok: 'Unlink', destructive: true);
    if (!ok) return;
    try {
      await ref.read(apiClientProvider).send('DELETE', '/abha/${link['id']}');
      ref.invalidate(abhaLinksProvider);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    final who = family.where((m) => m.id == _memberId).firstOrNull ?? family.where((m) => m.isSelf).firstOrNull ?? family.firstOrNull;
    final links = ref.watch(abhaLinksProvider);
    final link = who == null ? null : abhaFor(links.valueOrNull, who.id);
    final name = who?.name ?? '';
    Widget box0(Widget field) => Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kChipLine)),
          child: Material(type: MaterialType.transparency, child: field),
        );
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: NScreen(
        headerHeight: 90,
        header: TopBar(
            title: link == null ? 'Link ABHA health ID' : 'ABHA health ID',
            titleSize: 20,
            sub: who == null ? null : (who.isSelf ? name : 'For ${who.short} · $name')),
        bottom: who == null || link != null
            ? null
            : BottomBar(
                child: PrimaryButton(_txn == null ? 'Send code' : 'Verify and link',
                    loading: _busy, enabled: _txn == null ? _valid : _otp.text.length >= 4, onTap: () => _go(who)),
              ),
        slivers: [
          box(
            VStack(gap: 18, [
              if (family.length > 1)
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final m in family)
                    Choice(m.isSelf ? 'You' : m.short, selected: m.id == who?.id, onTap: () => setState(() {
                          _memberId = m.id;
                          _txn = null;
                          _otp.clear();
                        })),
                ]),
              _AbhaCard(
                  number: link == null ? '••-••••-••••-••••' : '${link['abhaNumber'] ?? ''}',
                  name: name.isEmpty ? '—' : name,
                  handle: link == null ? '—' : '${link['abhaAddress'] ?? '—'}',
                  linked: link != null),
              if (link != null)
                Center(child: LinkButton('Unlink this ABHA', size: 14, color: kRed, onTap: who == null ? null : () => _unlink(who, link)))
              else ...[
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Label('FIND THE ABHA BY'),
                  const SizedBox(height: 8),
                  Row(children: [
                    for (final (k, t) in const [('mobile', 'Linked mobile'), ('aadhaar', 'Aadhaar')]) ...[
                      if (k != 'mobile') const SizedBox(width: 8),
                      Expanded(
                          child: Choice(t, h: 44, radius: 14, selected: _method == k, onTap: () => setState(() {
                                _method = k;
                                _value.clear();
                                _txn = null;
                              }))),
                    ],
                  ]),
                  const SizedBox(height: 12),
                  box0(TextField(
                    scrollPadding: kFieldScrollPadding,
                    controller: _value,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(_method == 'mobile' ? 10 : 12)],
                    onChanged: (_) => setState(() => _txn = null),
                    cursorColor: kSapphire,
                    style: ts(size: 18, w: 700, ls: 0.04),
                    decoration: InputDecoration.collapsed(
                        hintText: tr(_method == 'mobile' ? '10-digit mobile' : '12-digit Aadhaar'), hintStyle: ts(size: 18, w: 600, color: kMuted)),
                  )),
                ]),
                AnimatedSize(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  child: _txn == null
                      ? const SizedBox(width: double.infinity)
                      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          const Label('CODE'),
                          const SizedBox(height: 6),
                          box0(TextField(
                            scrollPadding: kFieldScrollPadding,
                            controller: _otp,
                            autofocus: true,
                            keyboardType: TextInputType.number,
                            autofillHints: const [AutofillHints.oneTimeCode],
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                            onChanged: (_) => setState(() {}),
                            cursorColor: kSapphire,
                            style: ts(size: 20, w: 800, ls: 0.4),
                            decoration: InputDecoration.collapsed(hintText: '• • • •', hintStyle: ts(size: 20, color: kMuted)),
                          )),
                        ]),
                ),
                const T('We never store your Aadhaar number. The code goes to the mobile linked with the ABHA.',
                    size: 13, lh: 1.45, color: kSub),
              ],
            ]),
            t: 4,
            b: 20,
          ),
        ],
      ),
    );
  }
}

/// The ABHA card, drawn like the government card: a deep blue face, the
/// tricolour edge, a soft emblem ring, the number in big type.
class _AbhaCard extends StatelessWidget {
  const _AbhaCard({required this.number, required this.name, required this.handle, required this.linked});
  final String number;
  final String name;
  final String handle;
  final bool linked;

  @override
  Widget build(BuildContext context) => TextCap(
        max: 1.1,
        child: AspectRatio(
          aspectRatio: 1.62,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(begin: Alignment(-0.8, -1), end: Alignment(0.8, 1), colors: [kCobalt, kSapphire, kNavy]),
              boxShadow: [sh(0, 18, 36, kInk20)],
            ),
            child: Stack(children: [
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: RadialGradient(center: Alignment(1.1, -1.2), radius: 1.1, colors: [kAzure, kAzure00], stops: [0, 0.7])),
                ),
              ),
              for (final (size, alpha) in const [(240.0, kWhite06), (170.0, kWhite08), (100.0, kWhite10)])
                Positioned(
                  right: -size / 2 + 40,
                  top: -size / 2 + 30,
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: alpha, width: 1.2)),
                  ),
                ),
              // The tricolour edge.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 5,
                child: Row(children: [
                  Expanded(child: Container(color: const Color(0xFFF28C28))),
                  Expanded(child: Container(color: Colors.white)),
                  Expanded(child: Container(color: const Color(0xFF2E8B3E))),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      height: 26,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration:
                          BoxDecoration(color: kWhite16, borderRadius: BorderRadius.circular(8), border: Border.all(color: kWhite22)),
                      alignment: Alignment.center,
                      child: const T('ABHA', size: 12, w: 800, ls: 0.12, color: Colors.white),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: T('Ayushman Bharat Health Account', size: 11, w: 600, color: kOnDarkHi, ellipsis: true),
                    ),
                    Container(
                      height: 24,
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      decoration: BoxDecoration(color: linked ? kMint18 : kWhite10, borderRadius: BorderRadius.circular(999)),
                      alignment: Alignment.center,
                      child: T(linked ? 'Linked' : 'Not linked', size: 11, w: 800, color: linked ? kMintText : kOnDarkHi),
                    ),
                  ]),
                  const Spacer(),
                  const T('ABHA number', size: 12, color: kWhite70),
                  const SizedBox(height: 2),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: FittedBox(
                      key: ValueKey(number),
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: T(number, size: 24, w: 800, ls: 0.06, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const T('Name', size: 11, color: kWhite60),
                        T(name, size: 14, w: 700, color: Colors.white, ellipsis: true),
                      ]),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        const T('ABHA address', size: 11, color: kWhite60),
                        T(handle, size: 14, w: 700, color: Colors.white, ellipsis: true),
                      ]),
                    ),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      );
}

class EmergencyCardScreen extends ConsumerStatefulWidget {
  const EmergencyCardScreen({super.key});

  @override
  ConsumerState<EmergencyCardScreen> createState() => _EmergencyCardScreenState();
}

class _EmergencyCardScreenState extends ConsumerState<EmergencyCardScreen> {
  int? _id;
  bool _sharing = false;

  Future<void> _share(BuildContext c, Emergency e, {bool pdfOnly = false}) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      String? link;
      if (!pdfOnly) {
        try {
          final r = await ref.read(apiClientProvider).send('POST', '/family-members/${e.memberId}/emergency-card/share', body: const {'hours': 24});
          link = (r as Map?)?['url'] as String?;
        } catch (_) {}
      }
      final pdf = await emergencyPdf(e);
      if (!c.mounted) return;
      await shareWithFiles(
        c,
        text: pdfOnly ? 'Emergency card for ${e.name}' : '${e.text}${link == null ? '' : '\n\nLive card (valid 24 hours): $link'}',
        subject: 'Emergency card – ${e.name}',
        files: [ShareFile(fileName('${e.name} emergency card'), pdf)],
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _medicalId() async {
    await showAppSheet<void>(
      context,
      title: 'Add to Medical ID',
      subtitle: 'iPhone’s own Medical ID shows on the lock screen and to emergency services, even when the phone is locked.',
      builder: (c, sc) => SheetList(controller: sc, padding: sheetPad(c), children: [
        for (final (i, s) in const [
          'Open the Health app on this iPhone.',
          'Tap the profile picture at the top right, then Medical ID.',
          'Tap Edit and fill in blood group, allergies, medicines and emergency contacts from this card.',
          'Turn on Show When Locked and Share During Emergency Call.',
        ].indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Initials('${i + 1}', size: 28, fontSize: 13),
              const SizedBox(width: 12),
              Expanded(child: Padding(padding: const EdgeInsets.only(top: 4), child: T(s, size: 15, lh: 1.45))),
            ]),
          ),
        const SizedBox(height: 6),
        PrimaryButton('Open the Health app', onTap: () => openUrl('x-apple-health://')),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    _id ??= (family.where((m) => m.relation == 'father').firstOrNull ?? family.firstOrNull)?.id;
    final id = _id;
    final card = id == null ? null : ref.watch(emergencyProvider(id));
    final e = card?.valueOrNull;
    final onLock = ref.watch(lockScreenEmergencyProvider);
    final shownOnLock = onLock != null && onLock['memberId'] == id;

    Widget sec(String t, Widget c) => Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFF0E3E2)))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            T(t, size: 11, w: 800, ls: 0.1, color: const Color(0xFF8A6F6D)),
            const SizedBox(height: 6),
            c,
          ]),
        );
    Widget contact((String, String, String) ct) => Tap(
          scale: 0.98,
          label: 'Call ${ct.$1}',
          onTap: () => call(ct.$3.replaceAll(' ', '')),
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: kRedTint),
              child: const Center(child: Sv('k9cd021', size: 16, color: kRed)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(ct.$1, size: 14.5, w: 800),
                T([ct.$2, ct.$3].where((x) => x.isNotEmpty).join(' · '), size: 13, color: kSub),
              ]),
            ),
            const T('Call', size: 14, w: 800, color: kRed),
          ]),
        );

    return NScreen(
      headerHeight: 90,
      header: const TopBar(title: 'Emergency card', titleSize: 20, sub: 'What first responders need to know'),
      bottom: BottomBar(
        child: PrimaryButton('Call ambulance · 108', color: kRed, icon: const Sv('kb37874', size: 19, color: Colors.white), onTap: () async {
          final ok = await confirm(context, 'Call 108?', 'This calls the national ambulance service.', ok: 'Call');
          if (ok) call('108');
        }),
      ),
      slivers: [
        if (family.length > 1)
          box(
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(children: [
                for (final m in family) ...[
                  Choice(m.short, selected: m.id == id, onTap: () => setState(() => _id = m.id)),
                  const SizedBox(width: 8),
                ],
              ]),
            ),
            t: 4,
          ),
        box(
          card == null || (card.isLoading && e == null)
              ? const Padding(padding: EdgeInsets.all(60), child: Center(child: CupertinoActivityIndicator()))
              : e == null
                  ? const SwaraEmpty('Couldn’t load the card', body: 'Check your connection and try again.')
                  : VStack(gap: 16, [
                      Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: [sh(0, 18, 40, kInk12)]),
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
                                decoration: const BoxDecoration(shape: BoxShape.circle, color: kWhite20),
                                child: Center(
                                    child: T(e.name.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0]).join(),
                                        size: 17, w: 800, color: Colors.white)),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  const T('EMERGENCY MEDICAL INFO', size: 11, w: 800, ls: 0.12, color: kWhite85),
                                  const SizedBox(height: 2),
                                  T(e.name, size: 19, w: 800, color: Colors.white),
                                  if (e.about.isNotEmpty) T(e.about, size: 13, color: kWhite90),
                                ]),
                              ),
                              if (e.blood != null)
                                Column(children: [
                                  T(e.blood!, size: 26, w: 800, lh: 1, color: Colors.white),
                                  const T('Blood', size: 11, color: kWhite85),
                                ]),
                            ]),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              sec(
                                'ALLERGIES',
                                e.allergies.isEmpty
                                    ? const T('None known', size: 14, w: 600)
                                    : Wrap(spacing: 6, runSpacing: 6, children: [
                                        for (final a in e.allergies)
                                          Pill(a, bg: kRedTint, fg: kRed, size: 13, h: 28, icon: const Sv('k0a5a2d', size: 14, color: kRed)),
                                      ]),
                              ),
                              if (e.conditions.isNotEmpty)
                                sec('CONDITIONS', Wrap(spacing: 6, runSpacing: 6, children: [
                                  for (final c in e.conditions) Pill(c, bg: kBg, fg: kInk, size: 13, h: 28),
                                ])),
                              if (e.medicines.isNotEmpty) sec('CURRENT MEDICINES', T(e.medicines.join('\n'), size: 14, lh: 1.7, w: 600)),
                              if (e.contacts.isNotEmpty) sec('EMERGENCY CONTACTS', VStack(gap: 10, [for (final ct in e.contacts) contact(ct)])),
                              if (e.abha != null) sec('ABHA HEALTH ID', T(e.abha!, size: 14, w: 600)),
                            ]),
                          ),
                        ]),
                      ),
                      Card2(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Row(children: [
                          IconTile('k1276e9'),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              const T('Lock-screen widget', size: 15, w: 800),
                              T('Blood group, allergies and a contact on this phone’s lock screen, for ${e.name.split(' ').first}',
                                  size: 13, lh: 1.4, color: kSub),
                            ]),
                          ),
                          const SizedBox(width: 8),
                          NSwitch(
                            value: shownOnLock,
                            onChanged: (v) async {
                              await ref.read(lockScreenEmergencyProvider.notifier).set(v ? e : null);
                              if (v && context.mounted) {
                                toast(context, 'Now add the SarvaMed “Emergency” widget to your lock screen');
                              }
                            },
                          ),
                        ]),
                      ),
                      Card2(
                        padding: EdgeInsets.zero,
                        child: NRow(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(color: kRedTint, borderRadius: BorderRadius.circular(12)),
                            child: const Icon(CupertinoIcons.heart_fill, size: 19, color: kRed),
                          ),
                          title: 'Add to iPhone Medical ID',
                          sub: 'Shows even when the phone is locked',
                          chevron: true,
                          onTap: _medicalId,
                        ),
                      ),
                      Row(children: [
                        Expanded(
                          child: Builder(
                            builder: (c) => SecondaryButton(_sharing ? 'Preparing…' : 'Share card',
                                icon: const Sv('k060268', size: 17, color: kSapphire), onTap: () => _share(c, e)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Builder(
                            builder: (c) => SecondaryButton('Save PDF',
                                icon: const Sv('kb5387b', size: 17, color: kSapphire), onTap: () => _share(c, e, pdfOnly: true)),
                          ),
                        ),
                      ]),
                    ]),
          t: 12,
          b: 20,
        ),
      ],
    );
  }
}
