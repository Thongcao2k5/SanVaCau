import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_skeleton.dart';
import '../../cart/data/cart_api.dart';
import '../../cart/pages/cart_page.dart';
import '../../cart/widgets/cart_badge.dart';
import '../data/product_api.dart';
import '../models/product.dart';
import '../widgets/product_card.dart';
import 'product_detail_page.dart';

enum _ProductSort {
  defaultOrder('Mặc định', Icons.tune_rounded),
  featuredFirst('Nổi bật', Icons.star_rounded),
  priceLowToHigh('Giá tăng dần', Icons.arrow_upward_rounded),
  priceHighToLow('Giá giảm dần', Icons.arrow_downward_rounded);

  const _ProductSort(this.label, this.icon);
  final String label;
  final IconData icon;
}

class ProductListPage extends StatefulWidget {
  const ProductListPage({
    super.key,
    this.productApi,
    this.cartApi,
    this.onCartPressed,
  });

  final ProductApi? productApi;
  final CartApi? cartApi;
  final VoidCallback? onCartPressed;

  @override
  State<ProductListPage> createState() => _ProductListPageState();
}

class _ProductListPageState extends State<ProductListPage> {
  late final ProductApi _productApi;
  late final CartApi _cartApi;
  late Future<List<Product>> _productsFuture;

  final _searchController = TextEditingController();
  String _query = '';
  String? _categoryId;
  String? _categoryName;
  _ProductSort? _sortMode;
  List<ProductCategory>? _knownCategories;
  List<Product>? _cachedProducts;

  _ProductSort get _activeSortMode => _sortMode ?? _ProductSort.defaultOrder;
  bool get _hasFilters => _categoryId != null || _query.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _productApi = widget.productApi ?? ProductApi();
    _cartApi = widget.cartApi ?? CartApi();
    _loadLocalStage();
    _productsFuture = _loadProducts();
  }

  Future<void> _loadLocalStage() async {
    final cached = await _productApi.getCachedProducts();
    if (cached != null && mounted) {
      final map = <String, ProductCategory>{};
      for (final product in cached) {
        if (product.category.name.isNotEmpty) {
          map[product.category.id] = product.category;
        }
      }
      setState(() {
        _cachedProducts = cached;
        if ((_knownCategories ?? const []).isEmpty) {
          _knownCategories = map.values.toList();
        }
      });
    }
  }

  Future<List<Product>> _loadProducts({String? categoryId}) async {
    final products = await _productApi.getProducts(categoryId: categoryId);
    if (categoryId == null) {
      final map = <String, ProductCategory>{};
      for (final product in products) {
        if (product.category.name.isNotEmpty) {
          map[product.category.id] = product.category;
        }
      }
      _knownCategories = map.values.toList();
    }
    return products;
  }

  Future<void> _reloadProducts() async {
    final future = _loadProducts(categoryId: _categoryId);
    setState(() {
      _productsFuture = future;
    });
    try {
      await future;
    } catch (_) {
      // FutureBuilder renders the error state UI cleanly.
    }
  }

  void _selectCategory(String? categoryId, String? categoryName) {
    if (_categoryId == categoryId) return;
    setState(() {
      _categoryId = categoryId;
      _categoryName = categoryName;
    });
    _reloadProducts();
  }

  void _clearFilters() {
    setState(() {
      _categoryId = null;
      _categoryName = null;
      _query = '';
      _sortMode = _ProductSort.defaultOrder;
      _searchController.clear();
    });
    _reloadProducts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Product> _applySort(List<Product> items) {
    final sorted = List<Product>.from(items);
    double parsePrice(Product p) => double.tryParse(p.minPrice ?? '') ?? -1;

    switch (_activeSortMode) {
      case _ProductSort.defaultOrder:
        return sorted;
      case _ProductSort.featuredFirst:
        sorted.sort((a, b) {
          if (a.isFeatured == b.isFeatured) return 0;
          return a.isFeatured ? -1 : 1;
        });
        return sorted;
      case _ProductSort.priceLowToHigh:
        sorted.sort((a, b) {
          final pa = parsePrice(a);
          final pb = parsePrice(b);
          if (pa < 0 && pb < 0) return 0;
          if (pa < 0) return 1;
          if (pb < 0) return -1;
          return pa.compareTo(pb);
        });
        return sorted;
      case _ProductSort.priceHighToLow:
        sorted.sort((a, b) => parsePrice(b).compareTo(parsePrice(a)));
        return sorted;
    }
  }

  Widget _productTile(Product product) => ProductCard(
    key: ValueKey(product.id),
    product: product,
    productApi: _productApi,
    cartApi: _cartApi,
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductDetailPage(
          productId: product.id,
          initialProduct: product,
          onCartPressed: widget.onCartPressed == null
              ? null
              : () {
                  Navigator.of(context).pop();
                  widget.onCartPressed!();
                },
        ),
      ),
    ),
  );

  void _openCart() {
    final onCartPressed = widget.onCartPressed;
    if (onCartPressed != null) {
      onCartPressed();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => CartPage(cartApi: _cartApi)),
    );
  }

  Widget _buildStoreBanner(int totalCount, int featuredCount) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.ink, Color(0xFF232836), Color(0xFF5B161E)],
          stops: [0.0, 0.62, 1.0],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F0F172A),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -12,
            top: -12,
            child: Transform.rotate(
              angle: -0.22,
              child: Icon(
                Icons.sports_tennis_rounded,
                size: 86,
                color: Colors.white.withValues(alpha: 0.07),
              ),
            ),
          ),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Dụng cụ cầu lông chính hãng',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      featuredCount > 0
                          ? '$totalCount sản phẩm • $featuredCount mẫu nổi bật'
                          : '$totalCount sản phẩm sẵn sàng đặt hàng',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryStrip(List<ProductCategory> categories) {
    if (categories.isEmpty) return const SizedBox.shrink();
    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 1.8);

    return Container(
      height: 48 + (textScale - 1.0) * 14,
      color: AppColors.surface,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
        itemCount: categories.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            return _CategoryFilterPill(
              label: 'Tất cả',
              selected: _categoryId == null,
              onTap: () => _selectCategory(null, null),
            );
          }
          final category = categories[index - 1];
          return _CategoryFilterPill(
            label: category.name,
            selected: _categoryId == category.id,
            onTap: () => _selectCategory(category.id, category.name),
          );
        },
      ),
    );
  }

  Widget _buildCatalog(List<Product> products) {
    final sortedProducts = _applySort(products);
    final groups = <String, List<Product>>{};
    for (final product in sortedProducts) {
      groups.putIfAbsent(product.categoryId, () => []).add(product);
    }

    final showBanner =
        _categoryId == null &&
        _query.isEmpty &&
        _activeSortMode == _ProductSort.defaultOrder;
    final featuredCount = products.where((p) => p.isFeatured).length;

    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 1.8);

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = ((constraints.maxWidth - 44) / 2).clamp(100.0, 500.0);
        final cardExtent = cardWidth / 1.15 + 128 + (textScale - 1.0) * 96;

        return CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (showBanner)
              SliverToBoxAdapter(
                child: _buildStoreBanner(products.length, featuredCount),
              ),
            for (final entry in groups.entries) ...[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 18,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          entry.value.first.category.name.isEmpty
                              ? 'SẢN PHẨM KHÁC'
                              : entry.value.first.category.name.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      if (_categoryId == null)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            foregroundColor: AppColors.primary,
                            backgroundColor: AppColors.primarySoft,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          onPressed: () => _selectCategory(
                            entry.key,
                            entry.value.first.category.name,
                          ),
                          iconAlignment: IconAlignment.end,
                          icon: const Icon(
                            Icons.arrow_forward_rounded,
                            size: 14,
                          ),
                          label: const Text(
                            'Xem thêm',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: cardExtent,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _productTile(entry.value[index]),
                    childCount:
                        _categoryId == null &&
                            _query.isEmpty &&
                            _activeSortMode == _ProductSort.defaultOrder
                        ? entry.value.length.clamp(0, 4)
                        : entry.value.length,
                  ),
                ),
              ),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 96)),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 72,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderMuted),
        ),
        title: TextField(
          controller: _searchController,
          onChanged: (value) => setState(() => _query = value.trim()),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Tìm kiếm sản phẩm...',
            filled: true,
            fillColor: AppColors.surfaceMuted,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 11,
            ),
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: AppColors.textSecondary,
            ),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Xóa tìm kiếm',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _query = '');
                    },
                  ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.borderMuted),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: AppColors.primary,
                width: 1.5,
              ),
            ),
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderMuted),
            ),
            child: IconButton(
              tooltip: 'Giỏ hàng',
              color: AppColors.textPrimary,
              icon: const CartBadge(),
              onPressed: _openCart,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: FutureBuilder<List<Product>>(
              future: _productsFuture,
              builder: (context, snapshot) {
                final cached = _categoryId == null ? _cachedProducts : null;
                if (snapshot.connectionState == ConnectionState.waiting &&
                    cached == null) {
                  return const ProductGridSkeleton();
                }

                if (snapshot.hasError && cached == null) {
                  final error = snapshot.error;
                  final message = error is ApiException
                      ? error.message
                      : 'Không thể tải danh sách sản phẩm';

                  return _ProductStateMessage(
                    icon: Icons.wifi_off_outlined,
                    title: 'Có lỗi xảy ra',
                    message: message,
                    actionText: 'Thử lại',
                    onActionPressed: _reloadProducts,
                  );
                }

                final rawProducts =
                    snapshot.data ?? cached ?? const <Product>[];
                final products = rawProducts.where((product) {
                  final query = _query.toLowerCase();
                  return product.name.toLowerCase().contains(query) ||
                      (product.brand?.name.toLowerCase().contains(query) ??
                          false) ||
                      product.category.name.toLowerCase().contains(query);
                }).toList();

                final categoryMap = <String, ProductCategory>{
                  for (final cat
                      in _knownCategories ?? const <ProductCategory>[])
                    cat.id: cat,
                  for (final p in rawProducts)
                    if (p.category.name.isNotEmpty) p.category.id: p.category,
                };
                final categories = categoryMap.values.toList();

                final headerTitle = _categoryName ?? 'Tất cả sản phẩm';
                final headerCount = '${products.length} sản phẩm';

                return Column(
                  children: [
                    _buildCategoryStrip(categories),
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                      decoration: const BoxDecoration(
                        color: AppColors.surface,
                        border: Border(
                          bottom: BorderSide(color: AppColors.borderMuted),
                        ),
                      ),
                      child: Row(
                        children: [
                          if (_categoryId != null)
                            IconButton(
                              tooltip: 'Tất cả sản phẩm',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 36,
                                minHeight: 36,
                              ),
                              onPressed: _clearFilters,
                              icon: const Icon(Icons.arrow_back_rounded),
                            ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  headerTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                Text(
                                  headerCount,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          PopupMenuButton<_ProductSort>(
                            tooltip: 'Sắp xếp sản phẩm',
                            initialValue: _activeSortMode,
                            onSelected: (mode) =>
                                setState(() => _sortMode = mode),
                            itemBuilder: (context) => [
                              for (final mode in _ProductSort.values)
                                PopupMenuItem<_ProductSort>(
                                  value: mode,
                                  child: Row(
                                    children: [
                                      Icon(
                                        mode.icon,
                                        size: 18,
                                        color: mode == _activeSortMode
                                            ? AppColors.primary
                                            : AppColors.textSecondary,
                                      ),
                                      const SizedBox(width: 10),
                                      Flexible(
                                        child: Text(
                                          mode.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: mode == _activeSortMode
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: mode == _activeSortMode
                                                ? AppColors.primary
                                                : AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    _activeSortMode == _ProductSort.defaultOrder
                                    ? AppColors.surfaceMuted
                                    : AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color:
                                      _activeSortMode ==
                                          _ProductSort.defaultOrder
                                      ? AppColors.borderMuted
                                      : AppColors.primary.withValues(
                                          alpha: 0.25,
                                        ),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _activeSortMode.icon,
                                    size: 15,
                                    color:
                                        _activeSortMode ==
                                            _ProductSort.defaultOrder
                                        ? AppColors.textSecondary
                                        : AppColors.primary,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    _activeSortMode.label,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color:
                                          _activeSortMode ==
                                              _ProductSort.defaultOrder
                                          ? AppColors.textPrimary
                                          : AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: products.isEmpty
                          ? _ProductStateMessage(
                              icon: Icons.inventory_2_outlined,
                              title: _hasFilters
                                  ? 'Không tìm thấy sản phẩm'
                                  : 'Chưa có sản phẩm',
                              message: _hasFilters
                                  ? 'Thử từ khóa khác hoặc quay lại tất cả sản phẩm.'
                                  : 'Khi admin thêm sản phẩm, danh sách sẽ hiển thị ở đây.',
                              actionText: _hasFilters
                                  ? 'Xem tất cả sản phẩm'
                                  : 'Tải lại',
                              onActionPressed: _hasFilters
                                  ? _clearFilters
                                  : _reloadProducts,
                            )
                          : RefreshIndicator(
                              onRefresh: _reloadProducts,
                              child: _buildCatalog(products),
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryFilterPill extends StatelessWidget {
  const _CategoryFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.ink : AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? AppColors.ink : AppColors.borderMuted,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.textPrimary,
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductStateMessage extends StatelessWidget {
  const _ProductStateMessage({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionText,
    required this.onActionPressed,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionText;
  final VoidCallback onActionPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: AppColors.primary),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onActionPressed, child: Text(actionText)),
          ],
        ),
      ),
    );
  }
}
