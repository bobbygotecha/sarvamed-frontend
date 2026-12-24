import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/i18n.dart' show languages, setLanguage;
import '../../core/providers.dart';
import '../../native/kit/kit.dart';
import '../partner_layout.dart';
import '../push.dart';
import 'order_screen.dart' show showVerifySheet;
import 'pharmacy_data.dart';
import 'store_session.dart';

/// The store's own settings: open or closed, opening hours, and (read-only)
/// the address and the pincodes it delivers to.
class StoreSettingsScreen extends ConsumerStatefulWidget {
  const StoreSettingsScreen({super.key});

  @override
  ConsumerState<StoreSettingsScreen> createState() => _StoreSettingsScreenState();
}

class _StoreSettingsScreenState extends ConsumerState<StoreSettingsScreen> {
  bool _saving = false;

  Future<void> _save(Map<String, Object?> changes) async {
    setState(() => _saving = true);
    try {
      await ref.read(pharmacyRepoProvider).updateStore(changes);
      ref.invalidate(storeSettingsProvider);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _hours(Map<String, dynamic> s) async {
    TimeOfDay parse(Object? v, int fallback) {
      final p = '${v ?? ''}'.split(':');
      final h = p.length == 2 ? int.tryParse(p[0]) : null;
      final m = p.length == 2 ? int.tryParse(p[1]) : null;
      return h == null || m == null ? TimeOfDay(hour: fallback, minute: 0) : TimeOfDay(hour: h, minute: m);
    }

    String fmt(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    final open = await showTimePicker(context: context, initialTime: parse(s['opensAt'], 9), helpText: tr('Opens at'));
    if (open == null || !mounted) return;
    final close = await showTimePicker(context: context, initialTime: parse(s['closesAt'], 22), helpText: tr('Closes at'));
    if (close == null) return;
    await _save({'opensAt': fmt(open), 'closesAt': fmt(close)});
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(storeSettingsProvider);
    final session = ref.watch(storeSessionProvider);
    final s = value.valueOrNull;
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: kInk,
        title: const T('Store settings', size: 18, w: 800),
      ),
      body: s == null
          ? (value.hasError
              ? PartnerWidth(
                  child: ListView(padding: const EdgeInsets.all(20), children: [
                  LoadError(value.error, onRetry: () => ref.invalidate(storeSettingsProvider)),
                  const SizedBox(height: 24),
                  Center(child: LinkButton('Sign out', color: kRed, onTap: () => partnerSignOut(ref))),
                ]))
              : const Center(child: CupertinoActivityIndicator()))
          : PartnerWidth(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
              Card2(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T('${s['name'] ?? ''}'.isEmpty ? tr('Your store') : '${s['name']}', size: 20, w: 800),
                  if (_address(s).isNotEmpty) ...[
                    const SizedBox(height: 4),
                    T(_address(s), size: 14, color: kSub, lh: 1.4),
                  ],
                ]),
              ),
              const SizedBox(height: 12),
              Card2(
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T(s['isOpen'] == false ? 'Closed now' : 'Open now', size: 17, w: 800, color: s['isOpen'] == false ? kRed : kGreen),
                      const SizedBox(height: 2),
                      T(s['isOpen'] == false ? 'You get no new orders while closed.' : 'New orders come to you.', size: 13, color: kSub),
                    ]),
                  ),
                  if (_saving) const CupertinoActivityIndicator(),
                  NSwitch(value: s['isOpen'] != false, onChanged: (v) => _save({'isOpen': v})),
                ]),
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () => _hours(s),
                child: Card2(
                  child: Row(children: [
                    const Expanded(child: T('Opening hours', size: 15, w: 700)),
                    T(s['opensAt'] == null ? tr('Not set') : '${s['opensAt']} – ${s['closesAt']}', size: 15, color: kSub),
                    const Icon(Icons.chevron_right_rounded, color: kMuted),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              Card2(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const T('Delivers to', size: 13, w: 800, color: kSub),
                  const SizedBox(height: 8),
                  if ((s['pincodes'] as List? ?? const []).isEmpty)
                    const T('No delivery pincodes yet, so customers can’t order from you.', size: 14, lh: 1.4, color: kRed)
                  else
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final p in (s['pincodes'] as List? ?? const [])) Pill('$p'),
                    ]),
                  const SizedBox(height: 8),
                  const T('To change these, contact SarvaMed.', size: 13, color: kMuted),
                ]),
              ),
              // Several pharmacists per store: switched off for now
              // (PartnerConfig.pharmacyStaff).
              if (session.staffEnabled) ...[
                const SizedBox(height: 12),
                _OnDuty(session: session),
              ],
              const SizedBox(height: 12),
              Card2(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const T('Language', size: 13, w: 800, color: kSub),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, children: [
                    for (final l in languages)
                      ChoiceChip(
                        label: Text(tr(l.$1)),
                        selected: appLang.value == l.$2,
                        onSelected: (_) => setLanguage(ref.read(keyValueStoreProvider), l.$2),
                      ),
                  ]),
                ]),
              ),
              const SizedBox(height: 24),
              Center(child: LinkButton('Sign out', color: kRed, onTap: () => partnerSignOut(ref))),
            ])),
    );
  }

  static String _address(Map<String, dynamic> s) {
    final a = s['locationDetails'] is Map ? s['locationDetails'] as Map : const {};
    return [a['addressLine'], a['area'], a['city'], a['pincode']].where((x) => x != null && '$x'.isNotEmpty).join(', ');
  }
}

/// Who is at the counter now (only with PartnerConfig.pharmacyStaff on).
/// Kept on this device: the next verification is signed with this name.
class _OnDuty extends ConsumerWidget {
  const _OnDuty({required this.session});
  final StoreSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staff = session.staff;
    return Card2(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const T('Pharmacist on duty', size: 13, w: 800, color: kSub),
        const SizedBox(height: 8),
        if (staff == null)
          const T('Nobody yet. The next verification asks for the name and registration number.', size: 14, lh: 1.4, color: kBody)
        else
          T(tr('{0} · Reg. {1}').replaceAll('{0}', staff.name).replaceAll('{1}', staff.regNo), size: 15, w: 700),
        const SizedBox(height: 4),
        Wrap(children: [
          LinkButton(staff == null ? 'Add pharmacist' : 'Switch pharmacist', size: 14, onTap: () async {
            final r = await showVerifySheet(context, title: 'Pharmacist on duty', action: 'Save');
            if (r != null) await ref.read(storeSessionProvider.notifier).setStaff(StaffMember(name: r.$1, regNo: r.$2));
          }),
          if (staff != null) LinkButton('Clear', size: 14, color: kRed, onTap: () => ref.read(storeSessionProvider.notifier).clearStaff()),
        ]),
      ]),
    );
  }
}
