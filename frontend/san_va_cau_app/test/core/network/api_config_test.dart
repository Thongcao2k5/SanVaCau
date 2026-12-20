import 'package:flutter_test/flutter_test.dart';
import 'package:san_va_cau_app/core/constants/api_config.dart';

void main() {
  test(
    'ApiConfig defaults to Fly.io Cloud backend and resolves media URLs',
    () {
      expect(ApiConfig.baseUrl, 'https://sanvacau.fly.dev/api');
      expect(
        ApiConfig.resolveMediaUrl('/uploads/images/news-5-stringing.webp'),
        'https://sanvacau.fly.dev/uploads/images/news-5-stringing.webp',
      );
    },
  );
}
