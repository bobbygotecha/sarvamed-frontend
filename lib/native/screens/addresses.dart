import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/mobile_number.dart';
import '../../core/device/location.dart';
import '../../core/providers.dart';
import '../data/addresses.dart';
import '../data/order.dart';
import '../data/family.dart';
import '../kit/fields.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';

class AddressesScreen extends ConsumerStatefulWidget {
  const AddressesScreen({super.key});

  @override
  ConsumerState<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends ConsumerState<AddressesScreen> {
  bool _locating = false;

  Future<void> _edit([Address? a, Address? draft]) async {
    final src = a ?? draft;
    var label = src?.label ?? 'home';
    final line = TextEditingController(text: src?.line ?? '');
    final area = TextEditingController(text: src?.area ?? '');
    final city = TextEditingController(text: src?.city ?? (ref.read(sampleModeProvider) ? 'Bengaluru' : ''));
    final pin = TextEditingController(text: src?.pincode ?? '');
    final me = ref.read(meProvider).valueOrNull;
    final name = TextEditingController(text: (src?.name.isNotEmpty ?? false) ? src!.name : (me?.name ?? ''));
    final mobile = TextEditingController(text: (src?.mobile.isNotEmpty ?? false) ? src!.mobile : (me?.mobile ?? ''));
    String? problem;
    final ok = await showFormSheet<bool>(
      context,
      title: a == null ? 'New address' : 'Edit ${a.title}',
      action: a == null ? 'Save address' : 'Save changes',
      // One group, so iOS can fill the whole address from the user's card.
      body: (c, set) => AutofillGroup(child: VStack(gap: 14, [
        Wrap(spacing: 8, children: [
          for (final (k, t) in const [('home', 'Home'), ('work', 'Work'), ('other', 'Other')])
            Choice(t, selected: label == k, onTap: () => set(() => label = k)),
        ]),
        NField(label: 'Flat, building, street', controller: line, hint: 'Flat 302, 5th Block', autofocus: a == null && draft == null, autofill: const [AutofillHints.streetAddressLine1]),
        NField(label: 'Area', controller: area, hint: 'Koramangala', autofill: const [AutofillHints.streetAddressLine2]),
        Row(children: [
          Expanded(child: NField(label: 'City', controller: city, autofill: const [AutofillHints.addressCity])),
          const SizedBox(width: 12),
          Expanded(child: NField(label: 'PIN code', controller: pin, hint: '560034', keyboard: TextInputType.number, autofill: const [AutofillHints.postalCode])),
        ]),
        NField(label: 'Who receives it', controller: name, autofill: const [AutofillHints.name]),
        NField(label: 'Their mobile', controller: mobile, keyboard: TextInputType.phone, autofill: const [AutofillHints.telephoneNumberNational]),
        if (problem != null) T(problem!, size: 13, w: 600, color: kRed),
      ])),
      onDone: () {
        final p = pin.text.trim();
        final m = MobileNumber.normalize(mobile.text);
        problem = line.text.trim().isEmpty
            ? 'Add the flat, building and street.'
            : city.text.trim().isEmpty
                ? 'Add the city.'
            : !RegExp(r'^\d{6}$').hasMatch(p)
                ? 'PIN codes have 6 digits.'
                : m == null
                    ? 'Enter a 10-digit mobile number.'
                    : null;
        if (problem != null) {
          HapticFeedback.heavyImpact();
          return null;
        }
        return true;
      },
    );
    if (ok != true || !mounted) return;
    final next = Address(
      id: a?.id,
      label: label,
      name: name.text.trim(),
      mobile: MobileNumber.normalize(mobile.text)!,
      line: line.text.trim(),
      area: area.text.trim(),
      city: city.text.trim(),
      pincode: pin.text.trim(),
      isDefault: a?.isDefault ?? false,
    );
    try {
      await saveAddress(ref, next);
      HapticFeedback.mediumImpact();
      if (mounted) toast(context, a == null ? 'Address saved' : 'Address updated');
      if (mounted) {
        await Future<void>.delayed(const Duration(milliseconds: 1600));
        if (mounted) await warnIfNotServed(context, ref, next.pincode);
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<bool> _confirmDelete(Address a) =>
      confirm(context, 'Delete ${a.title}?', '${a.line}, ${a.cityLine}', ok: 'Delete', destructive: true);

  Future<void> _remove(Address a) async {
    try {
      await deleteAddress(ref, a);
      HapticFeedback.mediumImpact();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
      ref.invalidate(addressesProvider);
    }
  }

  Future<void> _delete(Address a) async {
    if (await _confirmDelete(a) && mounted) await _remove(a);
  }

  Future<void> _makeDefault(Address a) async {
    HapticFeedback.mediumImpact();
    try {
      await makeDefaultAddress(ref, a);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  /// Finds where the phone is and opens the form filled in with it.
  Future<void> _locate() async {
    setState(() => _locating = true);
    Located? here;
    try {
      here = await locate();
    } catch (_) {
      here = null;
    }
    if (!mounted) return;
    setState(() => _locating = false);
    if (here == null) {
      if (await locationBlocked()) {
        if (mounted &&
            await confirm(context, 'Location is off for SarvaMed', 'Turn it on in Settings to fill in your address.',
                ok: 'Open Settings')) {
          await openLocationSettings();
        }
      } else if (mounted) {
        toast(context, 'Couldn’t find your location. Add the address by hand.');
      }
      return;
    }
    HapticFeedback.mediumImpact();
    await _edit(
        null,
        Address(
          label: 'home',
          name: '',
          mobile: '',
          line: here.line,
          area: here.area,
          city: here.city,
          state: here.state,
          pincode: here.pincode,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(addressesProvider);
    final n = list.valueOrNull?.length;
    return NScreen(
      headerHeight: 84,
      onRefresh: () => ref.refresh(addressesProvider.future),
      header: TopBar(title: 'Saved addresses', titleSize: 19, sub: n == null ? 'Loading…' : '$n ${n == 1 ? 'address' : 'addresses'}'),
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
                              ? const SizedBox(width: 20, height: 20, child: CupertinoActivityIndicator(color: kSapphire, radius: 9))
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
          ]),
          t: 4,
        ),
        ...asyncSlivers(
          list,
          onRetry: () => ref.invalidate(addressesProvider),
          data: (items) => [
            for (final a in items)
              box(
                Swipe(id: a.id ?? a, confirm: () => _confirmDelete(a), onSwipe: () => _remove(a), child: _card(a, a.isDefault)),
                t: 12,
              ),
            if (items.isEmpty)
              box(const SwaraEmpty('No saved addresses yet', body: 'Add one to get medicines delivered.', frames: SwaraEmpty.relaxed), t: 8),
          ],
        ),
        box(const SizedBox(height: 20)),
      ],
    );
  }

  Widget _card(Address a, bool def) => AnimatedContainer(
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
                            boxShadow: [sh(0, 6, 12, kSapphire30)],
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
                  Flexible(child: T(a.title, size: 16, w: 800)),
                  if (def) ...[
                    const SizedBox(width: 8),
                    const Pill('Default', bg: kSapphire, fg: Colors.white, size: 11, w: 800, h: 22, padX: 8)
                  ],
                ]),
                const SizedBox(height: 3),
                T('${[a.line, if (a.area.isNotEmpty && !a.line.contains(a.area)) a.area].join(', ')}\n${a.cityLine}',
                    size: 13, lh: 1.45, color: kBody),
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
            // Large text: the buttons wrap onto a second line.
            Expanded(
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                _small('Edit', icon: 'k0b3484', outline: true, onTap: () => _edit(a)),
                if (!def) _small('Set as default', onTap: () => _makeDefault(a)),
              ]),
            ),
            Tap(
              scale: 0.88,
              onTap: () => _delete(a),
              label: 'Delete address',
              child: MinTap(
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: const Color(0xFFFBEFEF), borderRadius: BorderRadius.circular(11)),
                  child: const Center(child: Sv('k983d2c', size: 15, color: kRed)),
                ),
              ),
            ),
          ]),
        ]),
      );

  Widget _small(String t, {String? icon, bool outline = false, VoidCallback? onTap}) => Tap(
        scale: 0.94,
        onTap: onTap,
        child: LiquidGlass(height: 34, radius: 11, tint: outline ? null : const Color(0xD9E3ECF8), padding: const EdgeInsets.symmetric(horizontal: 14), child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Sv(icon, size: 14, color: kSapphire), const SizedBox(width: 6)],
            T(t, size: 13, w: 700, color: kSapphire),
          ])),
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
