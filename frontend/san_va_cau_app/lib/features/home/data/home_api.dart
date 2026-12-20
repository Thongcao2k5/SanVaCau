import '../../../core/network/api_client.dart';
import '../../../core/storage/local_stage_cache.dart';
import '../models/home_data.dart';

class HomeApi {
  HomeApi([ApiClient? apiClient]) : _apiClient = apiClient ?? ApiClient();

  static const String _cacheKey = 'home_data';
  final ApiClient _apiClient;

  Future<HomeData?> getCachedHomeData() async {
    final cached = await LocalStageCache.readMap(_cacheKey);
    if (cached == null) return null;
    try {
      return HomeData.fromJson(cached);
    } catch (_) {
      return null;
    }
  }

  Future<HomeData> getHomeData() async {
    final response = await _apiClient.get('/home');
    final data = response['data'] as Map<String, dynamic>? ?? {};
    await LocalStageCache.writeMap(_cacheKey, data);
    return HomeData.fromJson(data);
  }
}
