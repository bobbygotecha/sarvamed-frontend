import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/live_config.dart';
import '../../core/providers.dart';
import '../data/doses.dart';
import '../data/family.dart';
import '../data/records.dart';
import '../kit/kit.dart';
import '../nav.dart';

/// A family member's page on the live server: their health details (which
/// you can edit), what they've agreed to share, their medicines, ABHA and
/// emergency card.
class MemberLive extends ConsumerWidget {
  const MemberLive({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final family = ref.watch(familyProvider);
    final list = family.valueOrNull ?? const <Member>[];
    final m = list.where((x) => x.id == profileMemberId).firstOrNull ?? list.where((x) => x.isSelf).firstOrNull ?? list.firstOrNull;
    final top = MediaQuery.paddingOf(context).top;
    if (m == null) {
      return NScreen(
        headerHeight: 80,
        header: const TopBar(title: 'Profile', titleSize: 19),
        slivers: [
          box(
            family.hasError
                ? LoadError(family.error, onRetry: () => ref.invalidate(familyProvider))
                : (family.isLoading
                    ? const SkeletonCard(lines: 3)
                    : Card2(
                        child: Column(children: [
                        const T('No family profiles yet', size: 16, w: 800),
                        const SizedBox(height: 12),
                        PrimaryButton('Add someone', height: 48, onTap: () => go(context, 'AddMember')),
                      ]))),
            t: 4,
          ),
        ],
      );
    }
    final hp = ref.watch(healthProfileProvider(m.id)).valueOrNull ?? const <String, dynamic>{};
    final consent = ref.watch(memberConsentProvider(m.id));
    final abha = abhaFor(ref.watch(abhaLinksProvider).valueOrNull, m.id);
    final meds = {
      for (final d in ref.watch(dosesProvider).valueOrNull ?? const <Dose>[])
        if (d.memberId == m.id) d.name
    }.toList();
    final records = (ref.watch(recordsProvider).valueOrNull ?? const <HealthRecord>[]).where((r) => r.memberId == m.id).length;
    final blood = '${hp['bloodGroup'] ?? ''}'.isNotEmpty ? '${hp['bloodGroup']}'.replaceAll('-', '−') : m.bloodGroup;
    final allergies = [for (final a in (hp['allergies'] as List? ?? m.allergies)) '$a'];
    final conditions = [for (final c in (hp['conditions'] as List? ?? m.conditions)) '$c'];
    final eName = '${hp['emergencyName'] ?? ''}';
    final eMobile = '${hp['emergencyMobile'] ?? ''}';
    Widget stat(String v, String l) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(color: kWhite08, borderRadius: BorderRadius.circular(14), border: Border.all(color: kWhite12)),
            child: Column(children: [T(v, size: 17, w: 800, color: Colors.white), T(l, size: 11, color: kOnDark)]),
          ),
        );
    Widget info(String icon, String k, String v, {bool line = true, Color bg = kBlueTint, Color fg = kSapphire, VoidCallback? onTap}) {
      final row = Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: line ? const Border(top: BorderSide(color: kLine)) : null),
        child: Row(children: [
          IconTile(icon, bg: bg, fg: fg),
          const SizedBox(width: 12),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(k, size: 12, w: 700, color: kSub),
            T(v, size: 15, w: 700),
          ])),
          if (onTap != null) const Sv('k7d348b', size: 18, color: kMuted),
        ]),
      );
      return onTap == null ? row : Tap(scale: 0.99, onTap: onTap, child: row);
    }

    final switches = consent.valueOrNull;
    Widget sw(String key, String title, String sub) => NRow(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          title: title,
          sub: sub,
          trailing: NSwitch(
              value: switches?[key] == true, onChanged: switches == null ? (_) {} : (v) => _setConsent(context, ref, m.id, switches, key, v)),
          onTap: switches == null ? null : () => _setConsent(context, ref, m.id, switches, key, switches[key] != true),
        );

    return NScreen(
      underStatusBar: true,
      darkTop: true,
      onRefresh: () async {
        ref.invalidate(healthProfileProvider(m.id));
        ref.invalidate(memberConsentProvider(m.id));
        ref.invalidate(abhaLinksProvider);
        ref.invalidate(familyProvider);
        await ref.read(healthProfileProvider(m.id).future).catchError((_) => const <String, dynamic>{});
      },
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
                    onTap: () => editHealth(context, ref, m, hp),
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
                    child: Center(
                        child: T(
                            m.name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).take(2).map((e) => e[0].toUpperCase()).join(),
                            size: 24,
                            w: 800,
                            color: kSapphire)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T(m.name, size: 24, w: 800, color: Colors.white, maxLines: 1, ellipsis: true),
                      const SizedBox(height: 2),
                      T(
                          [
                            if (!m.isSelf) m.short,
                            if (m.age != null) '${m.age} ${tr('years')}',
                            if (m.gender == 'female' || m.gender == 'male') m.gender == 'female' ? tr('Female') : tr('Male'),
                          ].join(' · '),
                          size: 14,
                          color: kOnDark),
                    ]),
                  ),
                ]),
                const SizedBox(height: 18),
                Row(children: [
                  stat(blood == 'unknown' || blood.isEmpty ? '—' : blood, 'blood group'),
                  const SizedBox(width: 8),
                  stat('${meds.length}', 'medicines'),
                  const SizedBox(width: 8),
                  stat('$records', 'records'),
                ]),
              ]),
            ),
          ]),
        ),
        box(
          VStack(gap: 16, [
            Card2(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Expanded(child: T('Health', size: 16, w: 800)),
                  LinkButton('Edit', size: 14, onTap: () => editHealth(context, ref, m, hp)),
                ]),
                const SizedBox(height: 10),
                if (conditions.isEmpty)
                  const T('No conditions noted', size: 14, color: kSub)
                else
                  Wrap(spacing: 8, runSpacing: 8, children: [for (final c in conditions) Pill(c, w: 800, padX: 9)]),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(color: allergies.isEmpty ? kBg : kRedTint, borderRadius: BorderRadius.circular(14)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Sv('k6d9ba8', size: 18, color: allergies.isEmpty ? kSub : kRed),
                    const SizedBox(width: 10),
                    Expanded(
                      child: allergies.isEmpty
                          ? const T('No allergies noted', size: 13, lh: 1.45, color: kBody)
                          : Rt([R('${tr('Allergic to')} ${allergies.join(', ')}. ', w: 700), const R('Pharmacists see this on every order.')],
                              size: 13, lh: 1.45, color: const Color(0xFF5C2323)),
                    ),
                  ]),
                ),
              ]),
            ),
            if (meds.isNotEmpty)
              Card2(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    const Expanded(child: T('Current medicines', size: 16, w: 800)),
                    if (ref.watch(liveConfigProvider).on(Feature.refills)) LinkButton('Refill', size: 14, color: kInk, onTap: () => go(context, 'Refill')),
                  ]),
                  for (final n in meds)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(11)),
                          child: const Center(child: Sv('k10f0a7', size: 20)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: T(n, size: 15, w: 700)),
                      ]),
                    ),
                ]),
              ),
            Card2(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(children: [
                info('k011c5f', 'EMERGENCY CONTACT', eName.isEmpty ? tr('Not added yet') : [eName, if (eMobile.isNotEmpty) eMobile].join(' · '),
                    line: false, onTap: () => editHealth(context, ref, m, hp)),
                if (ref.watch(liveConfigProvider).on(Feature.abha)) info('k1e95e6', 'ABHA HEALTH ID', abha == null ? tr('Not linked yet · Link now') : '${abha['abhaNumber'] ?? abha['abhaAddress']}',
                    onTap: () {
                  profileMemberId = m.id;
                  go(context, 'ABHA');
                }),
                info('k0acf1c', 'EMERGENCY CARD', 'Blood group, allergies and contacts',
                    bg: kRedTint, fg: kRed, onTap: () => go(context, 'EmergencyCard')),
                if (ref.watch(liveConfigProvider).on(Feature.doctorConsults)) info('k4da952', 'DOCTOR VISIT', 'Results, medicines and questions on one page', onTap: () => go(context, 'VisitPrep')),
              ]),
            ),
            NGroup(title: m.isSelf ? 'WHAT YOU SHARE' : 'WHAT THEY SHARE', inset: 16, [
              sw('healthData', 'Use health details for care', 'Allergies and conditions guide pharmacists and Swara'),
              sw('shareWithDoctor', 'Share records with doctors', 'Doctors you consult can see reports and prescriptions'),
              sw('emergencyCard', 'Emergency card', 'Show blood group and contacts on the emergency card'),
            ]),
            if (consent.hasError && switches == null)
              LoadError(consent.error, onRetry: () => ref.invalidate(memberConsentProvider(m.id))),
            Row(children: [
              if (ref.watch(liveConfigProvider).on(Feature.records))
                Expanded(
                    child: SecondaryButton('Records',
                        icon: const Sv('k4da952', size: 17, color: kSapphire), onTap: () => go(context, 'Records'))),
              if (ref.watch(liveConfigProvider).on(Feature.records) && ref.watch(liveConfigProvider).on(Feature.doctorConsults)) const SizedBox(width: 10),
              if (ref.watch(liveConfigProvider).on(Feature.doctorConsults))
                Expanded(
                    child: SecondaryButton('Consult',
                        icon: const Sv('k201a36', size: 17, color: kSapphire), onTap: () => go(context, 'DocHome'))),
            ]),
          ]),
          t: 20,
          b: 20,
        ),
      ],
    );
  }

  static Future<void> _setConsent(
      BuildContext context, WidgetRef ref, int id, Map<String, dynamic> now, String key, bool v) async {
    HapticFeedback.selectionClick();
    final body = {
      'healthData': now['healthData'] == true,
      'shareWithDoctor': now['shareWithDoctor'] == true,
      'emergencyCard': now['emergencyCard'] == true,
      key: v,
    };
    try {
      await ref.read(apiClientProvider).send('PUT', '/family-members/$id/consent', body: body);
      ref.invalidate(memberConsentProvider(id));
    } catch (e) {
      if (context.mounted) toast(context, friendlyError(e));
    }
  }
}

const _bloods = ['A+', 'A−', 'B+', 'B−', 'O+', 'O−', 'AB+', 'AB−'];

/// Edit a member's health details: blood group, conditions, allergies,
/// height, weight and an emergency contact. Saves to the server.
Future<void> editHealth(BuildContext context, WidgetRef ref, Member m, Map<String, dynamic> hp) async {
  String? blood = '${hp['bloodGroup'] ?? m.bloodGroup}'.replaceAll('-', '−');
  if (!_bloods.contains(blood)) blood = null;
  String join(Object? l, List<String> fallback) => [for (final x in (l as List? ?? fallback)) '$x'].join(', ');
  final cond = TextEditingController(text: join(hp['conditions'], m.conditions));
  final allg = TextEditingController(text: join(hp['allergies'], m.allergies));
  final h = TextEditingController(text: (hp['heightCm'] as num? ?? 0) > 0 ? '${(hp['heightCm'] as num).round()}' : '');
  final w = TextEditingController(text: (hp['weightKg'] as num? ?? 0) > 0 ? '${hp['weightKg']}' : '');
  final en = TextEditingController(text: '${hp['emergencyName'] ?? ''}');
  final em = TextEditingController(text: '${hp['emergencyMobile'] ?? ''}');
  var saving = false;
  List<String> split(String s) => [for (final x in s.split(',')) if (x.trim().isNotEmpty) x.trim()];
  Widget field(String label, TextEditingController c, {String? hint, TextInputType? kb, int? max}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Label(label),
          const SizedBox(height: 6),
          CupertinoTextField(
            scrollPadding: kFieldScrollPadding,
            controller: c,
            keyboardType: kb,
            maxLength: max,
            inputFormatters: kb == TextInputType.number || kb == TextInputType.phone ? [FilteringTextInputFormatter.digitsOnly] : null,
            placeholder: hint == null ? null : tr(hint),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            style: ts(size: 16),
            decoration: BoxDecoration(color: kField, borderRadius: BorderRadius.circular(14), border: Border.all(color: kBorderStrong)),
          ),
        ]),
      );
  await showAppSheet<void>(
    context,
    title: m.isSelf ? 'Your health details' : 'Health details',
    subtitle: m.isSelf ? null : m.name,
    color: Colors.white,
    builder: (c, sc) => StatefulBuilder(
      builder: (c, set) => SingleChildScrollView(
        controller: sc,
        padding: sheetPad(c, top: 8).copyWith(bottom: 24 + MediaQuery.viewInsetsOf(c).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Label('BLOOD GROUP'),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final b in _bloods) Choice(b, selected: blood == b, onTap: () => set(() => blood = blood == b ? null : b)),
          ]),
          const SizedBox(height: 16),
          field('CONDITIONS', cond, hint: 'For example: diabetes, high BP'),
          field('ALLERGIES', allg, hint: 'For example: penicillin, sulfa'),
          Row(children: [
            Expanded(child: field('HEIGHT (CM)', h, kb: TextInputType.number, max: 3)),
            const SizedBox(width: 12),
            Expanded(child: field('WEIGHT (KG)', w, kb: const TextInputType.numberWithOptions(decimal: true), max: 5)),
          ]),
          field('EMERGENCY CONTACT', en, hint: 'Name'),
          field('THEIR MOBILE', em, hint: '10-digit mobile', kb: TextInputType.phone, max: 10),
          PrimaryButton('Save', loading: saving, onTap: () async {
            set(() => saving = true);
            try {
              await ref.read(apiClientProvider).send('PUT', '/family-members/${m.id}/health-profile', body: {
                if (apiBloodGroup(blood) != null) 'bloodGroup': apiBloodGroup(blood),
                'conditions': split(cond.text),
                'allergies': split(allg.text),
                if (int.tryParse(h.text) != null) 'heightCm': int.parse(h.text),
                if (double.tryParse(w.text) != null) 'weightKg': double.parse(w.text),
                if (en.text.trim().isNotEmpty) 'emergencyName': en.text.trim(),
                if (em.text.trim().length == 10) 'emergencyMobile': em.text.trim(),
              });
              ref.invalidate(healthProfileProvider(m.id));
              ref.invalidate(familyProvider);
              HapticFeedback.mediumImpact();
              if (c.mounted) Navigator.of(c).pop();
              if (context.mounted) toast(context, 'Health details saved');
            } catch (e) {
              set(() => saving = false);
              if (c.mounted) toast(c, friendlyError(e));
            }
          }),
        ]),
      ),
    ),
  );
}
