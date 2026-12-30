import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/data/api_exception.dart';
import '../native/kit/actions.dart';
import '../native/kit/kit.dart';
import 'partner_providers.dart';

/// How to reach the SarvaMed team (`GET /support`): phone, WhatsApp,
/// email and the hours someone answers. Empty fields are left out.
class PartnerSupport {
  const PartnerSupport({this.phone = '', this.whatsapp = '', this.email = '', this.hours = ''});

  factory PartnerSupport.from(Map<String, dynamic> m) {
    String s(String k) => m[k] == null ? '' : '${m[k]}'.trim();
    return PartnerSupport(phone: s('phone'), whatsapp: s('whatsapp'), email: s('email'), hours: s('hours'));
  }

  final String phone;
  final String whatsapp;
  final String email;
  final String hours;

  bool get isEmpty => phone.isEmpty && whatsapp.isEmpty && email.isEmpty;

  /// The WhatsApp chat link (digits only, with India's code when missing).
  String get whatsappLink {
    var d = whatsapp.replaceAll(RegExp(r'\D'), '');
    if (d.length == 10) d = '91$d';
    return 'https://wa.me/$d';
  }
}

final partnerSupportProvider = FutureProvider.autoDispose<PartnerSupport>((ref) async {
  return PartnerSupport.from(await ref.watch(partnerApiProvider).getMap('/support'));
});

/// "Contact SarvaMed": a sheet with Call, WhatsApp and Email rows (the
/// ones the server gives) and the hours. For the Pharmacy app's Store tab,
/// the rider's header menu and the admin menu.
Future<void> showPartnerHelp(BuildContext context, WidgetRef ref) {
  ref.invalidate(partnerSupportProvider);
  return showAppSheet<void>(
    context,
    title: 'Contact SarvaMed',
    subtitle: 'Questions about orders, payments or the app: we’re here to help.',
    builder: (c, sc) => _HelpBody(controller: sc),
  );
}

class _HelpBody extends ConsumerWidget {
  const _HelpBody({required this.controller});
  final ScrollController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(partnerSupportProvider);
    final s = value.valueOrNull;
    final List<Widget> body;
    if (s == null && value.hasError) {
      body = [
        Card2(
          child: Column(children: [
            const Icon(Icons.support_agent_rounded, size: 32, color: kSapphire),
            const SizedBox(height: 8),
            const T('Couldn’t load SarvaMed’s contacts', size: 16, w: 800, align: TextAlign.center),
            const SizedBox(height: 4),
            T(_offline(value.error) ? 'You’re offline. Check your connection and try again.' : 'Please try again in a little while.',
                size: 13, color: kSub, align: TextAlign.center),
            LinkButton('Try again', size: 14, onTap: () => ref.invalidate(partnerSupportProvider)),
          ]),
        ),
      ];
    } else if (s == null) {
      body = const [Padding(padding: EdgeInsets.all(24), child: CupertinoActivityIndicator())];
    } else if (s.isEmpty) {
      body = const [
        Card2(child: T('Contact details aren’t set up yet. Please ask your SarvaMed contact.', size: 14, color: kSub, lh: 1.4)),
      ];
    } else {
      body = [
        NGroup([
          if (s.phone.isNotEmpty)
            NRow(
              leading: const _Tile(Icons.call_outlined),
              title: 'Call',
              sub: s.phone,
              chevron: true,
              onTap: () => call(s.phone),
            ),
          if (s.whatsapp.isNotEmpty)
            NRow(
              leading: const _Tile(Icons.chat_outlined, bg: kGreenTint, fg: kGreen),
              title: 'WhatsApp',
              sub: s.whatsapp,
              chevron: true,
              onTap: () => openUrl(s.whatsappLink),
            ),
          if (s.email.isNotEmpty)
            NRow(
              leading: const _Tile(Icons.mail_outline_rounded),
              title: 'Email',
              sub: s.email,
              chevron: true,
              onTap: () => openUrl('mailto:${s.email}'),
            ),
        ]),
        if (s.hours.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.schedule_rounded, size: 16, color: kSub),
            const SizedBox(width: 6),
            Flexible(child: T(s.hours, size: 13, color: kSub, align: TextAlign.center)),
          ]),
        ],
      ];
    }
    return SheetList(controller: controller, padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: body);
  }

  static bool _offline(Object? e) => e is ApiException && e.code == 'network';
}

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
