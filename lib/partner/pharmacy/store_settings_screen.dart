import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/i18n.dart' show languages, setLanguage;
import '../../core/providers.dart';
import '../../native/kit/kit.dart';
import '../partner_help.dart';
import '../partner_shell.dart';
import '../push.dart';
import 'order_screen.dart' show showVerifySheet;
import 'pharmacy_data.dart';
import 'store_extras.dart';
import 'store_session.dart';

/// The store's own settings, as the customer's Account page: the store at
/// the top, then grouped rows: open or closed, opening hours, the pincodes
/// it delivers to (read-only), the pharmacist on duty (behind its switch),
/// language and sign-out.
class StoreSettingsScreen extends ConsumerStatefulWidget {
  const StoreSettingsScreen({super.key, this.inTab = false});

  /// The Store tab of the pharmacy's screens: a large title, no back.
  final bool inTab;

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
    final open = await pickTime(context, title: 'Opens at', initial: parse(s['opensAt'], 9));
    if (open == null || !mounted) return;
    final close = await pickTime(context, title: 'Closes at', initial: parse(s['closesAt'], 22));
    if (close == null) return;
    await _save({'opensAt': fmt(open), 'closesAt': fmt(close)});
  }

  Future<void> _signOut() async {
    if (!await confirm(context, 'Sign out?', 'New orders stop ringing on this device until you sign in again.', ok: 'Sign out', destructive: true)) {
      return;
    }
    await partnerSignOut(ref);
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(storeSettingsProvider);
    final session = ref.watch(storeSessionProvider);
    final s = value.valueOrNull;
    final now = ref.watch(clockProvider)();
    final slivers = <Widget>[
      if (widget.inTab) box(const PartnerTitle('Store', sub: 'Your store on SarvaMed'), t: 22),
      if (s == null && value.hasError) ...[
        box(LoadError(value.error, onRetry: () => ref.invalidate(storeSettingsProvider)), t: 16),
        box(NGroup([_signOutRow()]), t: 20),
      ] else if (s == null) ...[
        box(const SkeletonCard(lines: 3), t: 16),
        box(const SkeletonCard(), t: 12),
      ] else
        box(
          VStack(gap: 22, [
            _storeCard(s),
            const StoreTodayCard(),
            NGroup(title: 'ORDERS', inset: 16, [
              _openRow(s),
              _pauseRow(s, now),
              NRow(
                leading: const _Tile(Icons.schedule_rounded),
                title: 'Opening hours',
                trailing: T(s['opensAt'] == null ? tr('Not set') : '${s['opensAt']} – ${s['closesAt']}', size: 14, color: kSub),
                chevron: true,
                onTap: () => _hours(s),
              ),
            ]),
            _deliversTo(s),
            // Several pharmacists per store: switched off for now
            // (PartnerConfig.pharmacyStaff).
            if (session.staffEnabled) _OnDuty(session: session),
            const AlertSettingsGroup(),
            NGroup(title: 'HELP', inset: 16, [
              NRow(
                leading: const _Tile(Icons.support_agent_rounded),
                title: 'Contact SarvaMed',
                sub: 'Call, WhatsApp or email the SarvaMed team',
                chevron: true,
                onTap: () => showPartnerHelp(context, ref),
              ),
            ]),
            NGroup(title: 'LANGUAGE', inset: 16, [
              for (final l in languages)
                NRow(
                  title: l.$1,
                  trailing: appLang.value == l.$2 ? const Icon(Icons.check_rounded, color: kSapphire, size: 22) : null,
                  onTap: () => setLanguage(ref.read(keyValueStoreProvider), l.$2),
                ),
            ]),
            NGroup([_signOutRow()]),
          ]),
          t: widget.inTab ? 20 : 4,
        ),
    ];
    return NScreen(
      header: widget.inTab ? null : const TopBar(title: 'Store settings', titleSize: 19),
      headerHeight: widget.inTab ? 0 : 60,
      extraBottom: PartnerShellScope.footerOf(context),
      onRefresh: () {
        ref.invalidate(storeStatsProvider);
        return ref.refresh(storeSettingsProvider.future);
      },
      slivers: slivers,
    );
  }

  Widget _signOutRow() => NRow(
        leading: const _Tile(Icons.logout_rounded, bg: kRedTint, fg: kRed),
        title: 'Sign out',
        onTap: _signOut,
      );

  Widget _storeCard(Map<String, dynamic> s) {
    final name = '${s['name'] ?? ''}'.isEmpty ? tr('Your store') : '${s['name']}';
    final address = _address(s);
    return Layered(
      padding: const EdgeInsets.all(18),
      base: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(begin: Alignment(-0.4, -1), end: Alignment(0.4, 1), colors: [kNavyMid, kNavy]),
        boxShadow: [sh(0, 14, 30, kInk25)],
      ),
      overlay: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const RadialGradient(center: Alignment(0.8, -1), radius: 0.9, colors: [kGlow60, kGlow00]),
      ),
      child: Row(children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(color: kWhite12, borderRadius: BorderRadius.circular(16), border: Border.all(color: kWhite16)),
          child: const Icon(Icons.local_pharmacy_outlined, color: Colors.white, size: 26),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(name, size: 19, w: 800, color: Colors.white, ls: -0.01),
            if (address.isNotEmpty) ...[
              const SizedBox(height: 3),
              T(address, size: 13, lh: 1.4, color: kOnDark),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget _openRow(Map<String, dynamic> s) {
    final open = s['isOpen'] != false;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(children: [
        _Tile(open ? Icons.storefront_rounded : Icons.store_mall_directory_outlined, bg: open ? kGreenTint : kRedTint, fg: open ? kGreen : kRed),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(open ? 'Open now' : 'Closed now', size: 15, w: 800, color: open ? kGreen : kRed),
            T(open ? 'New orders come to you.' : 'You get no new orders while closed.', size: 13, color: kSub),
          ]),
        ),
        if (_saving) const Padding(padding: EdgeInsets.only(right: 8), child: CupertinoActivityIndicator()),
        NSwitch(value: open, onChanged: (v) => _save({'isOpen': v})),
      ]),
    );
  }

  Widget _pauseRow(Map<String, dynamic> s, DateTime now) {
    final until = storePausedUntil(s, now);
    return NRow(
      leading: _Tile(until == null ? Icons.pause_circle_outline_rounded : Icons.pause_circle_filled_rounded,
          bg: until == null ? kBlueTint : kAmberTint, fg: until == null ? kSapphire : kAmber),
      title: until == null ? 'Pause new orders' : 'New orders paused',
      sub: until == null ? 'For 15, 30 or 60 minutes when you’re busy' : tr('{0} left').replaceAll('{0}', timeLeft(until, now)),
      trailing: until == null ? null : LinkButton('Resume', size: 14, onTap: () => setStorePause(context, ref, null)),
      chevron: until == null,
      onTap: () => showPauseSheet(context, ref),
    );
  }

  Widget _deliversTo(Map<String, dynamic> s) {
    final pins = s['pincodes'] as List? ?? const [];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Padding(padding: EdgeInsets.fromLTRB(4, 0, 0, 8), child: Label('DELIVERS TO')),
      Card2(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (pins.isEmpty)
            const T('No delivery pincodes yet, so customers can’t order from you.', size: 14, lh: 1.4, color: kRed)
          else
            Wrap(spacing: 8, runSpacing: 8, children: [for (final p in pins) Pill('$p', h: 30, size: 13, padX: 12)]),
          const SizedBox(height: 10),
          const T('To change these, contact SarvaMed.', size: 13, color: kMuted),
        ]),
      ),
    ]);
  }

  static String _address(Map<String, dynamic> s) {
    final a = s['locationDetails'] is Map ? s['locationDetails'] as Map : const {};
    return [a['addressLine'], a['area'], a['city'], a['pincode']].where((x) => x != null && '$x'.isNotEmpty).join(', ');
  }
}

/// A row's icon in its tinted square, as the customer's settings rows.
class _Tile extends StatelessWidget {
  const _Tile(this.icon, {this.bg = kBlueTint, this.fg = kSapphire});
  final IconData icon;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, size: 20, color: fg),
      );
}

/// Who is at the counter now (only with PartnerConfig.pharmacyStaff on).
/// Kept on this device: the next verification is signed with this name.
class _OnDuty extends ConsumerWidget {
  const _OnDuty({required this.session});
  final StoreSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staff = session.staff;
    return NGroup(title: 'PHARMACIST ON DUTY', [
      NRow(
        leading: staff == null ? const _Tile(Icons.badge_outlined) : Initials(_initials(staff.name), size: 40, fontSize: 13),
        title: staff == null ? 'Nobody yet' : tr('{0} · Reg. {1}').replaceAll('{0}', staff.name).replaceAll('{1}', staff.regNo),
        sub: staff == null ? 'The next verification asks for the name and registration number.' : 'Signs the next verification on this device.',
      ),
      NRow(
        leading: const _Tile(Icons.swap_horiz_rounded),
        title: staff == null ? 'Add pharmacist' : 'Switch pharmacist',
        chevron: true,
        onTap: () async {
          final r = await showVerifySheet(context, title: 'Pharmacist on duty', action: 'Save');
          if (r != null) await ref.read(storeSessionProvider.notifier).setStaff(StaffMember(name: r.$1, regNo: r.$2));
        },
      ),
      if (staff != null)
        NRow(
          leading: const _Tile(Icons.person_remove_outlined, bg: kRedTint, fg: kRed),
          title: 'Clear',
          onTap: () => ref.read(storeSessionProvider.notifier).clearStaff(),
        ),
    ]);
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }
}
