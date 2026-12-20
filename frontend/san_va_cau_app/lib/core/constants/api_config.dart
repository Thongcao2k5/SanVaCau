import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

class ApiConfig {
  const ApiConfig._();

  /// URL Backend Cloud mặc định (Fly.io + TiDB Cloud).
  static const String cloudBaseUrl = 'https://sanvacau.fly.dev/api';

  /// Tùy chọn override sang backend local khi cần phát triển offline:
  ///   flutter run --dart-define=USE_LOCAL_BACKEND=true
  ///   flutter run --dart-define=API_BASE_URL=http://192.168.1.210:3000/api
  static const String pcIp = String.fromEnvironment(
    'PC_IP',
    defaultValue: '192.168.1.210',
  );

  static String get defaultBaseUrl {
    const bool useLocalBackend = bool.fromEnvironment(
      'USE_LOCAL_BACKEND',
      defaultValue: false,
    );
    const bool isPhysicalDevice = bool.fromEnvironment(
      'IS_PHYSICAL_DEVICE',
      defaultValue: false,
    );
    const bool usePcIp = bool.fromEnvironment('USE_PC_IP', defaultValue: false);

    if (isPhysicalDevice || usePcIp) {
      return 'http://$pcIp:3000/api';
    }

    if (useLocalBackend) {
      if (kIsWeb) return 'http://localhost:3000/api';
      try {
        if (Platform.isAndroid) return 'http://10.0.2.2:3000/api';
        if (Platform.isIOS) return 'http://localhost:3000/api';
      } catch (_) {
        // Fallback when dart:io Platform is unavailable.
      }
      return 'http://localhost:3000/api';
    }

    return cloudBaseUrl;
  }

  static String get baseUrl {
    const String envUrl = String.fromEnvironment('API_BASE_URL');
    if (envUrl.isNotEmpty) {
      return envUrl;
    }
    return defaultBaseUrl;
  }

  static String resolveMediaUrl(String? value) {
    if (value == null || value.isEmpty) return '';
    final uri = Uri.tryParse(value);
    if (uri != null && uri.hasScheme) return value;

    final apiUri = Uri.parse(baseUrl);
    final origin = apiUri.replace(path: '', query: null, fragment: null);
    return origin.resolve(value).toString();
  }
}
