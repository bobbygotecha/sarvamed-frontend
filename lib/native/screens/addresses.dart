import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../kit/fields.dart';
import '../kit/kit.dart';

class _Addr {
  _Addr(this.icon, this.label, this.line1, this.line2, this.contact);
  String icon;
  String label;
  String line1;
  String line2;
  String contact;
}

class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key});

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  final List<_Addr> _list = [
    _Addr('k229ee2', 'Home', 'Flat 302, 5th Block, Koramangala', 'Bengaluru 560034', 'Ananya · 98765 43210'),
    _Addr('k5bef67', 'Work', '2nd Floor, Prestige Tech Park, Bellandur', 'Bengaluru 560103', 'Ananya · 98765 43210'),
    _Addr('kc407cb', 'Papa’s house', '14, 3rd Cross, Jayanagar 4th Block', 'Bengaluru 560011', 'Rajesh · 98450 11223'),
  ];
  bool _locating = false;

  Future<void> _edit([_Addr? a]) async {
    final label = TextEditingController(text: a?.label ?? '');
    final l1 = TextEditingController(text: a?.line1 ?? '');
    final l2 = TextEditingController(text: a?.line2 ?? 'Bengaluru ');
    final who = TextEditingController(text: a?.contact ?? 'Ananya · 98765 43210');
    final ok = await showFormSheet<bool>(
      context,
      title: a == null ? 'New address' : 'Edit ${a.label}',
      action: a == null ? 'Save address' : 'Save changes',
      body: (c, set) => VStack(gap: 14, [
        Wrap(spacing: 8, children: [
          for (final t in const ['Home', 'Work', 'Other'])
            Choice(t,
                selected: label.text == t || (t == 'Other' && !['Home', 'Work'].contains(label.text) && label.text.isNotEmpty),
                onTap: () => set(() => label.text = t)),
        ]),
        NField(label: 'Name for this address', controller: label, hint: 'e.g. Maa’s house'),
        NField(label: 'Flat, building, street', controller: l1, hint: 'Flat 302, 5th Block, Koramangala', autofocus: a == null),
        NField(label: 'City and PIN code', controller: l2, hint: 'Bengaluru 560034'),
        NField(label: 'Contact at this address', controller: who),
      ]),
      onDone: () {
        if (l1.text.trim().isEmpty || label.text.trim().isEmpty) {
          HapticFeedback.heavyImpact();
          return null;
        }
        return true;
      },
    );
    if (ok != true || !mounted) return;
    HapticFeedback.mediumImpact();
    setState(() {
      if (a == null) {
        _list.add(_Addr(label.text == 'Work' ? 'k5bef67' : (label.text == 'Home' ? 'k229ee2' : 'kc407cb'), label.text.trim(),
            l1.text.trim(), l2.text.trim(), who.text.trim()));
      } else {
        a
          ..label = label.text.trim()
          ..line1 = l1.text.trim()
          ..line2 = l2.text.trim()
          ..contact = who.text.trim();
      }
    });
    toast(context, a == null ? 'Address saved' : 'Address updated');
  }

  Future<bool> _confirmDelete(_Addr a) =>
      confirm(context, 'Delete ${a.label}?', '${a.line1}, ${a.line2}', ok: 'Delete', destructive: true);

  Future<void> _delete(_Addr a) async {
    if (!await _confirmDelete(a) || !mounted) return;
    HapticFeedback.mediumImpact();
    setState(() => _list.remove(a));
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    setState(() => _locating = false);
    HapticFeedback.mediumImpact();
    toast(context, 'You’re near Flat 302, 5th Block, Koramangala');
  }

  @override
  Widget build(BuildContext context) {
    return NScreen(
      headerHeight: 84,
      header: TopBar(title: 'Saved addresses', titleSize: 19, sub: '${_list.length} ${_list.length == 1 ? 'address' : 'addresses'}'),
      bottom: BottomBar(child: PrimaryButton('Add a new address', icon: const Sv('kf50bdb', size: 19, color: Colors.white), onTap: _edit)),
      slivers: [
        box(
          VStack(gap: 12, [
            Tap(
              scale: 0.98,
              onTap: _locating ? null : _locate,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: kTealLine),
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kTealTint, kPaper]),
                ),
                child: Row(children: [
                  SizedBox(
                    width: 46,
                    height: 46,
                    child: Stack(clipBehavior: Clip.none, children: [
                      Container(
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), boxShadow: softShadow),
                        child: Center(
                          child: _locating
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: kSapphire))
                              : const Sv('k052533', size: 21, color: kSapphire),
                        ),
                      ),
                      const Positioned(right: -3, top: -3, child: _Gps()),
                    ]),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const T('Use my current location', size: 15, w: 800),
                      T(_locating ? 'Finding you…' : 'Detect your address with GPS', size: 13, color: kBody),
                    ]),
                  ),
                  const Sv('kea52fa', size: 18, color: kSub),
                ]),
              ),
            ),
            const Padding(padding: EdgeInsets.fromLTRB(4, 8, 4, 0), child: Label('SAVED')),
            for (var i = 0; i < _list.length; i++)
              Swipe(
                id: _list[i],
                confirm: () => _confirmDelete(_list[i]),
                onSwipe: () => setState(() => _list.removeAt(i)),
                child: _card(_list[i], i == 0),
              ),
          ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }

  Widget _card(_Addr a, bool def) => AnimatedContainer(
        key: ObjectKey(a),
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: def ? Border.all(color: kSapphire, width: 1.5) : null,
          boxShadow: [def ? sh(0, 10, 26, kInk08) : sh(0, 6, 18, kInk06)],
        ),
        child: Column(children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                width: 64,
                height: 64,
                child: CustomPaint(
                  painter: _MiniMap(),
                  child: Center(
                    child: Transform.translate(
                      offset: const Offset(0, -4),
                      child: Transform.rotate(
                        angle: -0.785,
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: kSapphire,
                            borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(15), topRight: Radius.circular(15), bottomRight: Radius.circular(15)),
                            boxShadow: [sh(0, 6, 12, const Color(0x4D193A65))],
                          ),
                          child: Transform.rotate(angle: 0.785, child: Center(child: Sv(a.icon, size: 14, color: Colors.white))),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: T(a.label, size: 16, w: 800)),
                  if (def) ...[
                    const SizedBox(width: 8),
                    const Pill('Default', bg: kSapphire, fg: Colors.white, size: 11, w: 800, h: 22, padX: 8)
                  ],
                ]),
                const SizedBox(height: 3),
                T('${a.line1}\n${a.line2}', size: 13, lh: 1.45, color: kBody),
                const SizedBox(height: 6),
                Row(children: [
                  const Sv('k9cd021', size: 12, color: kMuted),
                  const SizedBox(width: 6),
                  T(a.contact, size: 12, color: kMuted)
                ]),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          Container(height: 1, color: kLine),
          const SizedBox(height: 12),
          Row(children: [
            _small('Edit', icon: 'k0b3484', outline: true, onTap: () => _edit(a)),
            if (!def) ...[
              const SizedBox(width: 8),
              _small('Set as default', onTap: () {
                HapticFeedback.mediumImpact();
                setState(() {
                  _list.remove(a);
                  _list.insert(0, a);
                });
              }),
            ],
            const Spacer(),
            Tap(
              scale: 0.88,
              onTap: () => _delete(a),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: const Color(0xFFFBEFEF), borderRadius: BorderRadius.circular(11)),
                child: const Center(child: Sv('k983d2c', size: 15, color: kRed)),
              ),
            ),
          ]),
        ]),
      );

  Widget _small(String t, {String? icon, bool outline = false, VoidCallback? onTap}) => Tap(
        scale: 0.94,
        onTap: onTap,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: outline ? Colors.white : kBlueTint,
            borderRadius: BorderRadius.circular(11),
            border: outline ? Border.all(color: kChipLine, width: 1.5) : null,
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Sv(icon, size: 14, color: kSapphire), const SizedBox(width: 6)],
            T(t, size: 13, w: 700, color: kSapphire),
          ]),
        ),
      );
}

class _Gps extends StatelessWidget {
  const _Gps();
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 12,
        height: 12,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          const PulseRing(size: 12, color: kAzure),
          Container(decoration: BoxDecoration(shape: BoxShape.circle, color: kAzure, border: Border.all(color: Colors.white, width: 2))),
        ]),
      );
}

class _MiniMap extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = kBorderSoft);
    canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(s.width * 0.3 * 2, 0)
          ..lineTo(0, s.height * 0.3 * 2)
          ..close(),
        Paint()..color = const Color(0xFFDCEBE3));
    final road = Paint()..color = kWhite90;
    canvas.drawRect(Rect.fromLTWH(22, 0, 6, s.height), road);
    canvas.drawRect(Rect.fromLTWH(0, 26, s.width, 5), road);
  }

  @override
  bool shouldRepaint(_MiniMap old) => false;
}
