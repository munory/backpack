import 'package:flutter/services.dart';

/// Plays the bundled 8.6-second acoustic intro score natively on Android
/// (`R.raw.intro_v8`) with zero external plugin overhead. Silently no-ops on
/// platforms or tests without the channel.
class IntroAudioPlayer {
  static const _channel = MethodChannel('com.munory.backpack/intro_audio');

  static Future<void> play() async {
    try {
      await _channel.invokeMethod<void>('play');
    } on MissingPluginException {
      // Tests / non-Android platforms without native audio bridge.
    } on PlatformException {
      // Never block or crash the intro if audio hardware is busy.
    }
  }

  static Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } on MissingPluginException {
      // Tests / non-Android platforms without native audio bridge.
    } on PlatformException {
      // Ignore cleanup errors.
    }
  }
}
