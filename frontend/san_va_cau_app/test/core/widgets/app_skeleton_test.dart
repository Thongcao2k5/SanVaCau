import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:san_va_cau_app/core/widgets/app_skeleton.dart';
import 'package:san_va_cau_app/features/products/data/product_api.dart';
import 'package:san_va_cau_app/features/products/models/product.dart';
import 'package:san_va_cau_app/features/products/pages/product_list_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('skeleton presets render without overflow on narrow screens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final widgets = <Widget>[
      const HomeDataSkeleton(),
      const ProductGridSkeleton(),
      const ProductDetailSkeleton(),
      const CartListSkeleton(),
      const BookingBranchesSkeleton(),
      const BookingTimelineSkeleton(),
      const ListCardsSkeleton(),
      const DetailPageSkeleton(),
    ];

    for (final skeleton in widgets) {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: skeleton)));
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.takeException(), isNull);
    }

    // Replace tree before teardown to verify AnimationController disposes cleanly.
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pumpAndSettle();
  });

  testWidgets('ProductListPage shows ProductGridSkeleton while loading', (
    tester,
  ) async {
    final completer = Completer<List<Product>>();
    final api = _PendingProductApi(completer.future);

    await tester.pumpWidget(
      MaterialApp(home: ProductListPage(productApi: api)),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(ProductGridSkeleton), findsOneWidget);
    expect(tester.takeException(), isNull);

    completer.complete(const []);
    await tester.pumpAndSettle();

    expect(find.byType(ProductGridSkeleton), findsNothing);
  });
}

class _PendingProductApi extends ProductApi {
  _PendingProductApi(this._future);

  final Future<List<Product>> _future;

  @override
  Future<List<Product>?> getCachedProducts() async => null;

  @override
  Future<List<Product>> getProducts({String? categoryId, String? brandId}) =>
      _future;

  @override
  Future<List<ProductCategory>> getCategories() async => const [];

  @override
  Future<List<ProductBrand>> getBrands() async => const [];
}
