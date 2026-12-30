import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'rider_api.dart';

/// Opens other apps (Maps, the phone's dialler). Tests swap in a recorder.
class RiderLinks {
  const RiderLinks();

  /// True if an app took the link.
  Future<bool> open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}

/// The links that start turn-by-turn directions to [to], best first:
/// Google Maps' own navigation on Android; on iPhone Google Maps if it is
/// installed, else Apple Maps; the Google Maps website last everywhere.
/// The map point when there is one, else the address text.
List<Uri> navigationLinks(RiderPlace to, TargetPlatform platform) {
  final text = to.text.trim();
  if (!to.hasPoint && text.isEmpty) return const [];
  final dest = to.hasPoint ? '${to.lat},${to.lng}' : Uri.encodeComponent(text);
  final web = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$dest&travelmode=driving');
  return switch (platform) {
    TargetPlatform.android => [Uri.parse('google.navigation:q=$dest'), web],
    TargetPlatform.iOS => [
        Uri.parse('comgooglemaps://?daddr=$dest&directionsmode=driving'),
        Uri.parse('https://maps.apple.com/?daddr=$dest&dirflg=d'),
        web,
      ],
    _ => [web],
  };
}

/// Starts directions to [to] in the first app that takes them. False if
/// none did (nothing to go by, or no Maps at all).
Future<bool> startNavigation(RiderLinks links, RiderPlace to, {TargetPlatform? platform}) async {
  HapticFeedback.selectionClick();
  for (final uri in navigationLinks(to, platform ?? defaultTargetPlatform)) {
    if (await links.open(uri)) return true;
  }
  return false;
}

/// Rings [number] in the phone's dialler.
Future<bool> dial(RiderLinks links, String number) {
  HapticFeedback.lightImpact();
  return links.open(Uri(scheme: 'tel', path: number));
}
