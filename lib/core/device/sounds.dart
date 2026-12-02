import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// A soft two-note chime for finished moments (dose taken, order placed,
/// booking confirmed), with a haptic. Quiet when the phone is on silent.
abstract final class Sounds {
  static bool enabled = false;
  static AudioPlayer? _player;

  static Future<void> success() async {
    HapticFeedback.mediumImpact();
    if (!enabled) return;
    try {
      final p = _player ??= AudioPlayer()..setReleaseMode(ReleaseMode.stop);
      await p.setAudioContext(AudioContextConfig(respectSilence: true).build());
      await p.play(AssetSource('sounds/success.wav'), volume: 0.55);
    } catch (_) {
      // a missing sound never gets in the way
    }
  }
}
