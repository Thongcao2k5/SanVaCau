import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight local JSON cache persisted in [SharedPreferences] for instant startup.
class LocalStageCache {
  const LocalStageCache._();

  static const String _prefix = 'local_stage_';

  static Future<Map<String, dynamic>?> readMap(String key) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString('$_prefix$key');
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> writeMap(String key, Map<String, dynamic> value) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString('$_prefix$key', jsonEncode(value));
    } catch (_) {
      // Ignore storage failures in test or restricted environments.
    }
  }

  static Future<void> remove(String key) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove('$_prefix$key');
    } catch (_) {
      // Ignore storage failures in test or restricted environments.
    }
  }
}
