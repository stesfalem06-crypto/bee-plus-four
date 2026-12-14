import 'package:flutter/services.dart';

/// Four 2.0.1 native helpers (android/.../Four2Channel.kt, channel com.four.student/four2). Every call answers a
/// safe default when the native side is missing (tests, desktop).
class Four2Native {
  static const _ch = MethodChannel('com.four.student/four2');

  /// {boot: Settings.Global.BOOT_COUNT or -1, elapsed: SystemClock.elapsedRealtime()}
  static Future<({int boot, int elapsed})> clock() async {
    try {
      final m = await _ch.invokeMapMethod<String, Object?>('clock');
      return (boot: (m?['boot'] as num?)?.toInt() ?? -1, elapsed: (m?['elapsed'] as num?)?.toInt() ?? 0);
    } catch (_) {
      return (boot: -1, elapsed: 0);
    }
  }

  /// true only when the 4 AI app is installed AND signed with the expected 4 AI certificate (FourAiLink.kt).
  static Future<bool> fourAiPresent() async {
    try {
      return await _ch.invokeMethod<bool>('fourAi') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Post a notification now.
  static Future<void> notify(int id, String title, String body) async {
    try {
      await _ch.invokeMethod<void>('notify', {'id': id, 'title': title, 'body': body});
    } catch (_) {}
  }

  /// Post a notification at [atMs] (wall clock), optionally every day after. Replaces an alarm with the same id.
  static Future<void> schedule(int id, int atMs, String title, String body, {bool daily = false}) async {
    try {
      await _ch.invokeMethod<void>('schedule', {'id': id, 'at': atMs, 'title': title, 'body': body, 'daily': daily});
    } catch (_) {}
  }

  static Future<void> cancel(int id) async {
    try {
      await _ch.invokeMethod<void>('cancel', {'id': id});
    } catch (_) {}
  }

  /// Android 13+: ask once for the notification permission.
  static Future<void> askNotifyPermission() async {
    try {
      await _ch.invokeMethod<void>('askNotify');
    } catch (_) {}
  }
}
