import 'dart:io';

/// Total RAM in MB from /proc/meminfo ("MemTotal:  1945123 kB"), readable by apps on Android and Linux.
/// Null when it cannot be read or parsed (then the caller keeps the normal default).
Future<int?> totalRamMb() async => totalRamMbSync();

/// Synchronous on purpose: a real async file read never completes inside a widget test's fake clock,
/// and /proc/meminfo is a tiny kernel file that returns instantly.
int? totalRamMbSync() {
  try {
    if (!(Platform.isAndroid || Platform.isLinux)) return null;
    final lines = File('/proc/meminfo').readAsLinesSync();
    for (final l in lines) {
      if (!l.startsWith('MemTotal:')) continue;
      final m = RegExp(r'(\d+)').firstMatch(l);
      if (m == null) return null;
      return int.parse(m.group(1)!) ~/ 1024;
    }
  } catch (_) {}
  return null;
}

/// Parses MemTotal (kB) out of /proc/meminfo text; exposed for tests.
int? parseMemTotalMb(String text) {
  for (final l in text.split('\n')) {
    if (!l.startsWith('MemTotal:')) continue;
    final m = RegExp(r'(\d+)').firstMatch(l);
    return m == null ? null : int.parse(m.group(1)!) ~/ 1024;
  }
  return null;
}
