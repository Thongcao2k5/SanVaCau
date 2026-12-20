import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:san_va_cau_app/core/storage/local_stage_cache.dart';
import 'package:san_va_cau_app/core/storage/token_storage.dart';
import 'package:san_va_cau_app/features/addresses/data/address_api.dart';
import 'package:san_va_cau_app/features/app_status/pages/app_status_guard.dart';
import 'package:san_va_cau_app/features/auth/data/auth_api.dart';
import 'package:san_va_cau_app/features/auth/models/auth_user.dart';
import 'package:san_va_cau_app/features/auth/pages/session_role_gate.dart';
import 'package:san_va_cau_app/features/cart/data/cart_api.dart';
import 'package:san_va_cau_app/features/cart/data/cart_updates.dart';
import 'package:san_va_cau_app/features/cart/models/cart.dart';
import 'package:san_va_cau_app/features/help/data/help_api.dart';
import 'package:san_va_cau_app/features/notifications/data/notification_api.dart';

void main() {
  test('LocalStageCache stores and retrieves map payloads cleanly', () async {
    SharedPreferences.setMockInitialValues({});
    await LocalStageCache.writeMap('home_data', {'hello': 'sac'});
    final read = await LocalStageCache.readMap('home_data');
    expect(read, {'hello': 'sac'});

    await LocalStageCache.remove('home_data');
    expect(await LocalStageCache.readMap('home_data'), isNull);
  });

  test(
    'AuthApi readCachedProfile returns cached user and clearToken removes it',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = TokenStorage();
      final authApi = AuthApi(tokenStorage: storage);

      await storage.saveToken('jwt-token-123');
      await LocalStageCache.writeMap(
        'auth_user',
        const AuthUser(
          id: '10',
          email: 'sac@example.com',
          fullName: 'SAC Player',
          role: 'CUSTOMER',
          status: 'ACTIVE',
        ).toJson(),
      );

      final cached = await authApi.readCachedProfile();
      expect(cached, isNotNull);
      expect(cached!.email, 'sac@example.com');

      await authApi.logout();
      expect(await authApi.readCachedProfile(), isNull);
    },
  );

  testWidgets(
    'AppStatusGuard enters app immediately without blocking startup',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const MaterialApp(home: AppStatusGuard()));
      await tester.pump();

      expect(find.byType(SessionRoleGate), findsOneWidget);
      expect(find.text('Không thể kiểm tra phiên bản mới'), findsNothing);
    },
  );

  test('CartUpdates and CartApi Local Stage persist, hydrate badge, and reset cleanly', () async {
    SharedPreferences.setMockInitialValues({'auth_token': 'jwt-123'});
    CartUpdates.reset();
    await CartUpdates.lastPersist;
    addTearDown(CartUpdates.reset);

    const sampleCart = Cart(
      id: '1',
      customerId: '10',
      totalAmount: 2900000,
      items: [
        CartItem(
          id: '101',
          productVariantId: '5',
          quantity: 2,
          unitPrice: 1450000,
          lineTotal: 2900000,
          variant: CartVariant(
            id: '5',
            sku: 'YNX-4U',
            variantName: '4U G5',
            price: 1450000,
            product: CartProduct(id: '9', name: 'Yonex Astrox'),
          ),
        ),
      ],
    );

    CartUpdates.publish(sampleCart, changed: false);
    await CartUpdates.lastPersist;

    CartUpdates.quantity.value = 0;
    final cartApi = CartApi(tokenStorage: TokenStorage());
    await cartApi.hydrateBadgeFromLocalStage();

    expect(CartUpdates.quantity.value, 2);
    final cached = await cartApi.getCachedCart();
    expect(cached, isNotNull);
    expect(cached!.items.single.variant.product.name, 'Yonex Astrox');

    CartUpdates.reset();
    await CartUpdates.lastPersist;
    expect(CartUpdates.quantity.value, 0);
    expect(await cartApi.getCachedCart(), isNull);
  });

  test('AddressApi, HelpApi, and NotificationApi Local Stage cache settings & clear private data on logout', () async {
    SharedPreferences.setMockInitialValues({'auth_token': 'jwt-123'});
    final storage = TokenStorage();
    final addressApi = AddressApi(tokenStorage: storage);
    final helpApi = HelpApi(tokenStorage: storage);
    final notificationApi = NotificationApi(tokenStorage: storage);

    await LocalStageCache.writeMap('addresses_list', {
      'addresses': [
        {
          'id': '1',
          'recipientName': 'Nguyễn Văn A',
          'phone': '0901234567',
          'addressLine': '12 Nguyễn Trãi',
          'isDefault': true,
        },
      ],
    });
    await LocalStageCache.writeMap('notifications_unread_count', {'count': 4});
    await LocalStageCache.writeMap('help_faqs', {
      'faqs': [
        {
          'id': '1',
          'category': 'Đặt sân',
          'question': 'Hủy sân như thế nào?',
          'answer': 'Mở lịch sử đặt sân để hủy.',
        },
      ],
    });

    final cachedAddresses = await addressApi.getCachedAddresses();
    final cachedUnread = await notificationApi.getCachedUnreadCount();
    final cachedHelp = await helpApi.getCachedHelpContent();

    expect(cachedAddresses?.single.recipientName, 'Nguyễn Văn A');
    expect(cachedUnread, 4);
    expect(cachedHelp?.faqs.single.question, 'Hủy sân như thế nào?');

    await storage.clearToken();
    expect(await addressApi.getCachedAddresses(), isNull);
    expect(await notificationApi.getCachedUnreadCount(), isNull);
    expect((await helpApi.getCachedHelpContent())?.faqs.length, 1);
  });

  test(
    'AddressApi, HelpApi, and NotificationApi Local Stage cache settings & clear private data on logout',
    () async {
      SharedPreferences.setMockInitialValues({'auth_token': 'jwt-123'});
      final storage = TokenStorage();
      final addressApi = AddressApi(tokenStorage: storage);
      final helpApi = HelpApi(tokenStorage: storage);
      final notificationApi = NotificationApi(tokenStorage: storage);

      await LocalStageCache.writeMap('addresses_list', {
        'addresses': [
          {
            'id': '1',
            'recipientName': 'Nguyễn Văn A',
            'phone': '0901234567',
            'addressLine': '12 Nguyễn Trãi',
            'isDefault': true,
          },
        ],
      });
      await LocalStageCache.writeMap('notifications_unread_count', {'count': 4});
      await LocalStageCache.writeMap('help_faqs', {
        'faqs': [
          {
            'id': '1',
            'category': 'Đặt sân',
            'question': 'Hủy sân như thế nào?',
            'answer': 'Mở lịch sử đặt sân để hủy.',
          },
        ],
      });

      final cachedAddresses = await addressApi.getCachedAddresses();
      final cachedUnread = await notificationApi.getCachedUnreadCount();
      final cachedHelp = await helpApi.getCachedHelpContent();

      expect(cachedAddresses?.single.recipientName, 'Nguyễn Văn A');
      expect(cachedUnread, 4);
      expect(cachedHelp?.faqs.single.question, 'Hủy sân như thế nào?');

      await storage.clearToken();
      expect(await addressApi.getCachedAddresses(), isNull);
      expect(await notificationApi.getCachedUnreadCount(), isNull);
      expect((await helpApi.getCachedHelpContent())?.faqs.length, 1);
    },
  );
}
