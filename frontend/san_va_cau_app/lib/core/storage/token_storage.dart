import 'package:shared_preferences/shared_preferences.dart';

import '../../features/cart/data/cart_updates.dart';
import 'local_stage_cache.dart';

class TokenStorage {
  static const String _tokenKey = 'auth_token';

  Future<String?> readToken() async {
    final preferences = await SharedPreferences.getInstance();
    try {
      await preferences.reload();
    } catch (_) {
      // Ignore reload errors in non-standard test environments.
    }
    return preferences.getString(_tokenKey);
  }

  Future<void> saveToken(String token) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_tokenKey, token);
    CartUpdates.reset();
  }

  Future<void> clearToken() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_tokenKey);
    await LocalStageCache.remove('auth_user');
    await LocalStageCache.remove('addresses_list');
    await LocalStageCache.remove('notifications_unread_count');
    CartUpdates.reset();
  }
}
