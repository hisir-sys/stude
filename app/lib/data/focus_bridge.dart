import 'dart:typed_data';

import 'package:flutter/services.dart';

/// Talks to the Android side of the focus session: the foreground service that
/// keeps the timer alive with the screen off, showing the focus screen over the
/// lock screen, and dimming the display. Every call is ignored where the
/// native side is missing, so tests and other platforms are unaffected.
class FocusBridge {
  static const _ch = MethodChannel('stude/lock');

  static Future<void> _call(String m, [Map<String, Object?>? args]) async {
    try {
      await _ch.invokeMethod<void>(m, args);
    } catch (_) {}
  }

  /// True when the screen is on. Defaults to true if it cannot be asked.
  static Future<bool> interactive() async {
    try {
      return (await _ch.invokeMethod<bool>('isInteractive')) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> overLock(bool on) => _call('overLock', {'on': on});

  static Future<void> dim(bool on) => _call('dim', {'on': on});

  /// Notification with a live timer. [whenMs] is the epoch time the chronometer
  /// is counted from (stopwatch) or to (countdown, [down] true). 0 shows no timer.
  static Future<void> run({
    required String title,
    required String text,
    required int whenMs,
    required bool down,
  }) =>
      _call('service', {'mode': 'run', 'title': title, 'text': text, 'when': whenMs, 'down': down});

  /// The student left the app. The service stops itself after two minutes.
  static Future<void> away({required String title, required String text}) =>
      _call('service', {'mode': 'away', 'title': title, 'text': text});

  static Future<void> stop() => _call('service', {'mode': 'stop'});

  // ---- Focus guard: block or pause chosen apps -----------------------------

  /// Whether the two Android permissions the guard needs are granted.
  static Future<({bool usage, bool overlay})> guardPerms() async {
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('guardPerms');
      return (usage: m?['usage'] == true, overlay: m?['overlay'] == true);
    } catch (_) {
      return (usage: false, overlay: false);
    }
  }

  static Future<void> openUsageSettings() => _call('guardUsage');
  static Future<void> openOverlaySettings() => _call('guardOverlay');

  /// Apps with a launcher icon (package, name, small PNG icon), sorted by name.
  static Future<List<({String pkg, String name, Uint8List? icon})>> installedApps() async {
    try {
      final l = await _ch.invokeListMethod<Map<dynamic, dynamic>>('guardApps');
      return [
        for (final m in l ?? const <Map<dynamic, dynamic>>[])
          (pkg: '${m['pkg']}', name: '${m['name']}', icon: m['icon'] is Uint8List ? m['icon'] as Uint8List : null),
      ];
    } catch (_) {
      return [];
    }
  }

  static Future<void> guardConfig(Map<String, Object?> cfg) => _call('guardConfig', cfg);
}
