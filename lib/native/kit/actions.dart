import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/i18n.dart';

/// [text] in the app's language: the whole message if it has a translation,
/// else line by line.
String trMessage(String text) {
  final whole = tr(text);
  if (whole != text || !text.contains('\n')) return whole;
  return text.split('\n').map((l) => l.trim().isEmpty ? l : tr(l)).join('\n');
}

/// Opens the iOS share sheet with [text].
Future<void> shareText(BuildContext context, String text) async {
  text = trMessage(text);
  HapticFeedback.selectionClick();
  final box = context.findRenderObject() as RenderBox?;
  try {
    await SharePlus.instance.share(ShareParams(
      text: text,
      sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  } catch (_) {
    // no share sheet in tests
  }
}

/// Starts a phone call.
Future<void> call(String number) async {
  HapticFeedback.lightImpact();
  try {
    await launchUrl(Uri(scheme: 'tel', path: number));
  } catch (_) {}
}

/// Opens a link or another app (`x-apple-health://`).
Future<void> openUrl(String url) async {
  HapticFeedback.selectionClick();
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
}
