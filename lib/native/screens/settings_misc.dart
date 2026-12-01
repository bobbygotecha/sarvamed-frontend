import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../features/home/swara_sheet.dart';
import '../data/session.dart';
import '../kit/actions.dart';
import '../kit/kit.dart';
import '../nav.dart';

Widget _iconBox(String icon) => Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(12)),
      child: Center(child: Sv(icon, size: 19, color: kSapphire)),
    );

Widget _label(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 0, 0, 8), child: T(t, size: 12, w: 800, ls: 0.12, color: kSub));

class LanguageScreen extends StatefulWidget {
  const LanguageScreen({super.key});

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  String _pick = nLanguage;
  static const _langs = [
    ('E', 'English', 'English'),
    ('ह', 'हिन्दी', 'Hindi'),
    ('ಕ', 'ಕನ್ನಡ', 'Kannada'),
    ('த', 'தமிழ்', 'Tamil'),
    ('త', 'తెలుగు', 'Telugu'),
    ('म', 'मराठी', 'Marathi'),
    ('ব', 'বাংলা', 'Bengali'),
  ];

  @override
  Widget build(BuildContext context) {
    return NScreen(
      headerHeight: 84,
      header: const TopBar(title: 'App language', titleSize: 19, sub: 'Medicine names stay in English'),
      bottom: BottomBar(
        child: PrimaryButton('Apply', onTap: () {
          HapticFeedback.mediumImpact();
          nLanguage = _pick;
          toast(context, _pick == 'English' ? 'Language set to English' : 'Language set to $_pick. More screens are being translated');
          back(context);
        }),
      ),
      slivers: [
        box(
          VStack(gap: 10, [
            for (final l in _langs)
              Tap(
                scale: 0.98,
                onTap: () => setState(() => _pick = l.$3),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _pick == l.$3 ? kSapphire : const Color(0xFFE8EDF4), width: 1.5),
                    boxShadow: _pick == l.$3 ? [sh(0, 8, 20, const Color(0x1F193A65))] : const [],
                  ),
                  child: Row(children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(12)),
                      child: Center(child: T(l.$1, size: 15, w: 800, color: kSapphire)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        T(l.$2, size: 15, w: 700),
                        const SizedBox(height: 2),
                        T(l.$3, size: 13, lh: 1.4, color: kSub),
                      ]),
                    ),
                    NRadio(value: _pick == l.$3),
                  ]),
                ),
              ),
          ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }
}

class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  final Map<String, bool> _on = {'Share records with family': true, 'Anonymous research': false, 'Offers and updates': true};

  @override
  Widget build(BuildContext context) {
    NRow toggle(String t, String s) => NRow(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          title: t,
          sub: s,
          trailing: NSwitch(value: _on[t]!, onChanged: (v) => setState(() => _on[t] = v)),
          onTap: () => setState(() => _on[t] = !_on[t]!),
        );
    NRow link(String icon, String t, {String? s, VoidCallback? onTap}) => NRow(
          leading: _iconBox(icon),
          title: t,
          sub: s,
          chevron: true,
          onTap: onTap ?? () => toast(context, 'Opening $t…'),
        );
    return NScreen(
      headerHeight: 80,
      header: const TopBar(title: 'Privacy and data', titleSize: 19),
      slivers: [
        box(
          VStack(gap: 18, [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(18)),
              child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Sv('k12814a', size: 22, color: kSapphire),
                SizedBox(width: 12),
                Expanded(
                  child: Rt([
                    R('Your health data is yours. ', w: 700, color: kInk),
                    R('Prescriptions are only seen by licensed pharmacists, and we never sell your data.'),
                  ], size: 13, lh: 1.5, color: Color(0xFF2A3A52)),
                ),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _label('PERMISSIONS'),
              NGroup(inset: 16, [
                toggle('Share records with family', 'Family members you add can see shared records'),
                toggle('Anonymous research', 'Help improve care with anonymised data'),
                toggle('Offers and updates', 'Occasional messages about savings'),
              ]),
            ]),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _label('YOUR DATA'),
              NGroup([
                link('kdf6fa6', 'Download my data', s: 'Orders, records and profile, as a ZIP', onTap: () => toast(context, 'We’ll email you a download link within 24 hours')),
                link('kf6efbc', 'Privacy policy'),
                link('kf6efbc', 'Terms of use'),
              ]),
            ]),
            Tap(
              scale: 0.98,
              onTap: () async {
                final ok = await confirm(context, 'Delete your account?', 'Your orders, records and family profiles will be removed after 30 days. This can’t be undone.', ok: 'Delete', destructive: true);
                if (ok && context.mounted) toast(context, 'Deletion requested. We’ll confirm by SMS');
              },
              child: Container(
                height: 52,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFEBC9C9))),
                child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Sv('k983d2c', size: 18, color: Color(0xFFA23B3B)),
                  SizedBox(width: 8),
                  T('Delete my account', size: 15, w: 700, color: Color(0xFFA23B3B)),
                ]),
              ),
            ),
          ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }
}

class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  final _q = TextEditingController();

  static const _topics = [
    ('k4d7b0e', 'Orders and delivery', 'Track, cancel or change an order'),
    ('kf6efbc', 'Prescriptions', 'Uploads, verification and validity'),
    ('kd26d86', 'Payments and refunds', 'Refund status, failed payments'),
    ('k30df1d', 'Family and account', 'Members, addresses, login'),
  ];
  static const _articles = [
    'How long does verification take?',
    'Why was my prescription rejected?',
    'When will my refund arrive?',
    'How do I add a family member?',
    'Can I change my delivery address?',
    'How do I cancel an order?',
    'Which prescriptions are valid?',
  ];

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim().toLowerCase();
    final hits = q.isEmpty ? <String>[] : _articles.where((a) => a.toLowerCase().contains(q)).toList();
    Widget chip(String t, VoidCallback onTap) => Tap(
          scale: 0.95,
          onTap: onTap,
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: kChipLine, width: 1.5)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [T(t, size: 13, w: 700, color: const Color(0xFF33445C))]),
          ),
        );
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: NScreen(
        headerHeight: 84,
        header: const TopBar(title: 'Help and support', titleSize: 19, sub: 'We usually reply in under 2 minutes'),
        slivers: [
          box(
            VStack(gap: 18, [
              Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [sh(0, 6, 16, const Color(0x0F10243E))]),
                child: Row(children: [
                  const Sv('k058f30', size: 19, color: kSub),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Material(
                      type: MaterialType.transparency,
                      child: TextField(
                        controller: _q,
                        onChanged: (_) => setState(() {}),
                        textInputAction: TextInputAction.search,
                        cursorColor: kSapphire,
                        style: ts(size: 15),
                        decoration: InputDecoration.collapsed(hintText: 'Search help articles', hintStyle: ts(size: 15, color: kMuted)),
                      ),
                    ),
                  ),
                  if (q.isNotEmpty)
                    Tap(
                      onTap: () => setState(_q.clear),
                      child: const Sv('k983d2c', size: 16, color: kMuted),
                    ),
                ]),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                child: q.isEmpty
                    ? const SizedBox(width: double.infinity)
                    : NGroup(inset: 16, [
                        if (hits.isEmpty) const NRow(title: 'No articles match', sub: 'Try “refund” or “prescription”, or chat with us'),
                        for (final h in hits) NRow(title: h, chevron: true, onTap: () => showSwaraSheet(context, firstName: 'Ananya')),
                      ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(padding: EdgeInsets.only(bottom: 10), child: T('YOUR RECENT ORDER', size: 12, w: 800, ls: 0.12, color: kSub)),
                Card2(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Tap(
                      scale: 0.99,
                      onTap: () => go(context, 'RxOnTheWay'),
                      child: Row(children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(12)),
                          child: const Center(child: Sv('k10f0a7', size: 24)),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            T('#SM-482913 · On the way', size: 15, w: 700),
                            T('3 medicines for Papa · ₹590', size: 13, color: kSub),
                          ]),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      chip('Where is my order?', () => go(context, 'RxOnTheWay')),
                      chip('Change address', () => go(context, 'Addresses')),
                      chip('Cancel order', () async {
                        final ok = await confirm(context, 'Cancel this order?', 'It’s already on the way, so Ravi will bring it back to the store. Your ₹590 is refunded in 3 to 5 days.', ok: 'Cancel order', destructive: true);
                        if (ok && context.mounted) toast(context, 'Cancellation requested');
                      }),
                    ]),
                  ]),
                ),
              ]),
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(padding: EdgeInsets.only(bottom: 10), child: T('BROWSE TOPICS', size: 12, w: 800, ls: 0.12, color: kSub)),
                NGroup([
                  for (final t in _topics)
                    NRow(
                      leading: _iconBox(t.$1),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      title: t.$2,
                      sub: t.$3,
                      chevron: true,
                      onTap: () => setState(() => _q.text = t.$2.split(' ').first),
                    ),
                ]),
              ]),
              Row(children: [
                Expanded(child: PrimaryButton('Chat with us', icon: const Sv('ked6f7b', size: 18, color: Colors.white), onTap: () => showSwaraSheet(context, firstName: 'Ananya'))),
                const SizedBox(width: 10),
                Expanded(child: SecondaryButton('Call 1800 123', icon: const Sv('k9cd021', size: 18, color: kSapphire), onTap: () => call('1800123456'))),
              ]),
            ]),
            t: 4,
            b: 20,
          ),
        ],
      ),
    );
  }
}
