import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/providers.dart';
import '../kit/kit.dart';

bool _checked = false;

/// On the live server, orders and health features need the person's consent
/// (`GET /consents`). If any is missing, ask once per launch.
Future<void> checkConsent(BuildContext context, WidgetRef ref) async {
  if (_checked || ref.read(sampleModeProvider)) return;
  _checked = true;
  final api = ref.read(apiClientProvider);
  Map<String, dynamic> c;
  try {
    c = await api.getMap('/consents');
  } catch (_) {
    _checked = false;
    return;
  }
  if (c['allAccepted'] == true || !context.mounted) return;
  final missing = [for (final m in (c['missing'] as List? ?? const ['privacy', 'terms', 'health_data'])) '$m'];
  var saving = false;
  await showAppSheet<void>(
    context,
    title: 'One quick thing',
    color: Colors.white,
    builder: (sc, ctl) => StatefulBuilder(
      builder: (sc, set) => SingleChildScrollView(
        controller: ctl,
        padding: sheetPad(sc, top: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const T('Before you order or add health details, please agree to how we care for your data.',
              size: 15, lh: 1.5, color: kBody),
          const SizedBox(height: 14),
          const Rt([
            R('I agree to the '),
            R('Terms', w: 700),
            R(' and '),
            R('Privacy Policy', w: 700),
            R(', and consent to SarvaMed using my health information to provide care.'),
          ], size: 14, lh: 1.5, color: kInk2),
          const SizedBox(height: 20),
          PrimaryButton('I agree', loading: saving, onTap: () async {
            set(() => saving = true);
            try {
              await api.send('POST', '/consents', body: {'types': missing});
              HapticFeedback.mediumImpact();
              if (sc.mounted) Navigator.of(sc).pop();
            } catch (e) {
              set(() => saving = false);
              if (sc.mounted) toast(sc, friendlyError(e));
            }
          }),
          const SizedBox(height: 4),
          SizedBox(height: 44, child: Center(child: LinkButton('Not now', size: 14, color: kSub, onTap: () => Navigator.of(sc).pop()))),
        ]),
      ),
    ),
  );
}
