import '../../../core/network/api_client.dart';
import '../../../core/storage/local_stage_cache.dart';
import '../../../core/storage/token_storage.dart';
import '../models/cart.dart';
import 'cart_updates.dart';

class CartApi {
  CartApi({ApiClient? apiClient, TokenStorage? tokenStorage})
    : _apiClient = apiClient ?? ApiClient(),
      _tokenStorage = tokenStorage ?? TokenStorage();

  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;

  Future<Cart?> getCachedCart() async {
    try {
      final token = await _tokenStorage.readToken();
      if (token == null || token.isEmpty) return null;
      final cached = await LocalStageCache.readMap(CartUpdates.cacheKey);
      if (cached == null) return null;
      return Cart.fromJson(cached);
    } catch (_) {
      return null;
    }
  }

  Future<void> hydrateBadgeFromLocalStage() async {
    final cached = await getCachedCart();
    if (cached != null) {
      CartUpdates.publish(cached, changed: false, persist: false);
    }
  }

  Future<Cart> getCart() async {
    final response = await _apiClient.get('/cart', token: await _readToken());
    final data = response['data'] as Map<String, dynamic>;

    return CartUpdates.publish(
      Cart.fromJson(data['cart'] as Map<String, dynamic>),
      changed: false,
    );
  }

  Future<Cart> addItem({
    required String productVariantId,
    required int quantity,
  }) async {
    final response = await _apiClient.post(
      '/cart/items',
      token: await _readToken(),
      body: {'productVariantId': productVariantId, 'quantity': quantity},
    );
    final data = response['data'] as Map<String, dynamic>;

    return CartUpdates.publish(
      Cart.fromJson(data['cart'] as Map<String, dynamic>),
      changed: true,
    );
  }

  Future<Cart> updateQuantity({
    required String itemId,
    required int quantity,
  }) async {
    final response = await _apiClient.patch(
      '/cart/items/$itemId',
      token: await _readToken(),
      body: {'quantity': quantity},
    );
    final data = response['data'] as Map<String, dynamic>;

    return CartUpdates.publish(
      Cart.fromJson(data['cart'] as Map<String, dynamic>),
      changed: true,
    );
  }

  Future<Cart> removeItem(String itemId) async {
    final response = await _apiClient.delete(
      '/cart/items/$itemId',
      token: await _readToken(),
    );
    final data = response['data'] as Map<String, dynamic>;

    return CartUpdates.publish(
      Cart.fromJson(data['cart'] as Map<String, dynamic>),
      changed: true,
    );
  }

  Future<Cart> clearCart() async {
    final response = await _apiClient.delete(
      '/cart',
      token: await _readToken(),
    );
    final data = response['data'] as Map<String, dynamic>;

    return CartUpdates.publish(
      Cart.fromJson(data['cart'] as Map<String, dynamic>),
      changed: true,
    );
  }

  Future<String> _readToken() async {
    final token = await _tokenStorage.readToken();

    if (token == null || token.isEmpty) {
      throw const ApiException(statusCode: 401, message: 'Bạn chưa đăng nhập');
    }

    return token;
  }
}
