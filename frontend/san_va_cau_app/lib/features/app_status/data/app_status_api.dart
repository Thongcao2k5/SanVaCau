import '../../../core/network/api_client.dart';
import '../../../core/storage/local_stage_cache.dart';
import '../models/app_status.dart';

class AppStatusApi {
  AppStatusApi({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  static const String _cacheKey = 'app_status';
  final ApiClient _apiClient;

  Future<AppStatus?> getCachedAppStatus() async {
    final cached = await LocalStageCache.readMap(_cacheKey);
    if (cached == null) return null;
    try {
      return AppStatus.fromJson(cached);
    } catch (_) {
      return null;
    }
  }

  Future<AppStatus> getAppStatus(String platform, String version) async {
    final response = await _apiClient.get(
      '/app-status',
      queryParameters: {'platform': platform, 'version': version},
    );
    final data = response['data'] as Map<String, dynamic>;
    await LocalStageCache.writeMap(_cacheKey, data);

    return AppStatus.fromJson(data);
  }
}
