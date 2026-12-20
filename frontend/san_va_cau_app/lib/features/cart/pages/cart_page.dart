import '../data/cart_updates.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_skeleton.dart';
import '../../../core/constants/api_config.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../data/cart_api.dart';
import '../models/cart.dart';
import '../../orders/pages/checkout_page.dart';

class CartPage extends StatefulWidget {
  const CartPage({super.key, this.cartApi, this.onSelectionChanged});

  final CartApi? cartApi;
  final ValueChanged<bool>? onSelectionChanged;

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  late final CartApi _cartApi;
  late Future<Cart> _cartFuture;
  Cart? _cachedCart;
  final _pendingItemIds = <String>{};
  final _selected = <String>{};
  final _dismissedItemIds = <String>{};
  final _itemKeyVersions = <String, int>{};
  bool _lastReportedHasSelection = false;

  void _notifySelectionChanged() {
    final hasSelection = _selected.isNotEmpty;
    if (_lastReportedHasSelection == hasSelection) return;
    _lastReportedHasSelection = hasSelection;
    widget.onSelectionChanged?.call(hasSelection);
  }

  void _updateSelection(VoidCallback update) {
    setState(update);
    _notifySelectionChanged();
  }

  @override
  void initState() {
    super.initState();
    _cartApi = widget.cartApi ?? CartApi();
    _loadLocalStage();
    _cartFuture = _cartApi.getCart();
    CartUpdates.revision.addListener(_onCartChanged);
  }

  Future<void> _loadLocalStage() async {
    final cached = await _cartApi.getCachedCart();
    if (cached != null && mounted) {
      setState(() => _cachedCart = cached);
    }
  }

  @override
  void dispose() {
    CartUpdates.revision.removeListener(_onCartChanged);
    super.dispose();
  }

  void _reloadCart() {
    setState(() {
      _cartFuture = _cartApi.getCart();
    });
  }

  void _onCartChanged() {
    final cart = CartUpdates.latest;
    if (cart == null) {
      _reloadCart();
    } else if (mounted) {
      setState(() {
        _selected.retainAll(cart.items.map((item) => item.id));
        _cartFuture = Future.value(cart);
      });
      _notifySelectionChanged();
    }
  }

  Cart _buildOptimisticQuantityCart(
    Cart baseCart,
    CartItem target,
    int quantity,
  ) {
    final updatedItems = quantity <= 0
        ? baseCart.items.where((i) => i.id != target.id).toList()
        : baseCart.items
              .map(
                (i) => i.id == target.id
                    ? CartItem(
                        id: i.id,
                        productVariantId: i.productVariantId,
                        quantity: quantity,
                        unitPrice: i.unitPrice,
                        lineTotal: i.unitPrice * quantity,
                        variant: i.variant,
                      )
                    : i,
              )
              .toList();
    return Cart(
      id: baseCart.id,
      customerId: baseCart.customerId,
      items: updatedItems,
      totalAmount: updatedItems.fold<double>(0, (s, i) => s + i.lineTotal),
    );
  }

  Future<void> _updateQuantity(
    Cart currentCart,
    CartItem item,
    int quantity,
  ) async {
    if (_pendingItemIds.contains(item.id)) return;
    final optimisticCart = _buildOptimisticQuantityCart(
      currentCart,
      item,
      quantity,
    );
    setState(() {
      _pendingItemIds.add(item.id);
      _selected.retainAll(optimisticCart.items.map((i) => i.id));
      _cartFuture = Future.value(optimisticCart);
    });
    _notifySelectionChanged();
    CartUpdates.publish(optimisticCart, changed: true);

    try {
      final cart = quantity <= 0
          ? await _cartApi.removeItem(item.id)
          : await _cartApi.updateQuantity(itemId: item.id, quantity: quantity);
      if (mounted) {
        setState(() {
          _selected.retainAll(cart.items.map((item) => item.id));
          _cartFuture = Future.value(cart);
        });
        _notifySelectionChanged();
      }
    } catch (error) {
      CartUpdates.publish(currentCart, changed: true);
      if (mounted) {
        setState(() {
          _selected.retainAll(currentCart.items.map((i) => i.id));
          _cartFuture = Future.value(currentCart);
        });
        _notifySelectionChanged();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is ApiException
                  ? error.message
                  : 'Không thể cập nhật số lượng. Vui lòng thử lại.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pendingItemIds.remove(item.id));
    }
  }

  void _dismissAndRemoveItem(CartItem item, Cart currentCart) {
    final wasSelected = _selected.contains(item.id);
    final optimisticCart = _buildOptimisticQuantityCart(currentCart, item, 0);
    _updateSelection(() {
      _selected.remove(item.id);
      _dismissedItemIds.add(item.id);
      _pendingItemIds.add(item.id);
      _cartFuture = Future.value(optimisticCart);
    });
    CartUpdates.publish(optimisticCart, changed: true);
    unawaited(_removeWithUndo(item, currentCart, wasSelected: wasSelected));
  }

  Future<void> _removeWithUndo(
    CartItem item,
    Cart currentCart, {
    required bool wasSelected,
  }) async {
    VoidCallback? dismissNotice;
    final deleteFuture = _cartApi.removeItem(item.id);
    final undoFuture = _showUndoNotice(
      onReady: (dismiss) {
        dismissNotice = dismiss;
      },
    );

    late final Cart deletedCart;
    try {
      deletedCart = await deleteFuture;
    } catch (error) {
      dismissNotice?.call();
      CartUpdates.publish(currentCart, changed: true);
      if (!mounted) return;
      setState(() {
        if (wasSelected) _selected.add(item.id);
        _itemKeyVersions.update(
          item.id,
          (version) => version + 1,
          ifAbsent: () => 1,
        );
        _dismissedItemIds.remove(item.id);
        _pendingItemIds.remove(item.id);
        _cartFuture = Future.value(currentCart);
      });
      _notifySelectionChanged();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiException ? error.message : 'Không thể xóa sản phẩm',
          ),
        ),
      );
      return;
    }

    if (!mounted) return;
    setState(() {
      _pendingItemIds.remove(item.id);
      _cartFuture = Future.value(deletedCart);
    });

    final shouldUndo = await undoFuture;
    if (!shouldUndo || !mounted) return;

    setState(() => _pendingItemIds.add(item.id));
    try {
      final restored = await _cartApi.addItem(
        productVariantId: item.productVariantId,
        quantity: item.quantity,
      );
      if (!mounted) return;
      if (wasSelected) {
        final restoredItem = restored.items
            .where(
              (candidate) =>
                  candidate.productVariantId == item.productVariantId,
            )
            .firstOrNull;
        if (restoredItem != null) _selected.add(restoredItem.id);
      }
      setState(() {
        _itemKeyVersions.update(
          item.id,
          (version) => version + 1,
          ifAbsent: () => 1,
        );
        _dismissedItemIds.remove(item.id);
        _cartFuture = Future.value(restored);
      });
      _notifySelectionChanged();
    } catch (error) {
      if (mounted) {
        setState(() {
          _cartFuture = Future.value(deletedCart);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is ApiException
                  ? error.message
                  : 'Không thể hoàn tác. Vui lòng thêm lại sản phẩm.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pendingItemIds.remove(item.id));
    }
  }

  Future<bool> _showUndoNotice({void Function(VoidCallback dismiss)? onReady}) {
    final completer = Completer<bool>();
    final overlay = Overlay.of(context);
    late OverlayEntry entry;
    Timer? timer;
    var closed = false;

    void close(bool undo) {
      if (closed) return;
      closed = true;
      timer?.cancel();
      entry.remove();
      completer.complete(undo);
    }

    onReady?.call(() => close(false));

    entry = OverlayEntry(
      builder: (overlayContext) {
        final topInset = MediaQuery.viewPaddingOf(overlayContext).top;
        final screenWidth = MediaQuery.sizeOf(overlayContext).width;
        return Positioned(
          top: topInset + 12,
          right: 12,
          width: screenWidth.clamp(0, 330).toDouble() - 24,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) => Transform.translate(
              offset: Offset(24 * (1 - value), 0),
              child: Opacity(opacity: value, child: child),
            ),
            child: Material(
              color: AppColors.primarySoft,
              elevation: 8,
              shadowColor: AppColors.primary.withValues(alpha: 0.16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: AppColors.primary.withValues(alpha: 0.2),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline_rounded,
                      color: AppColors.primary,
                      size: 21,
                    ),
                    const SizedBox(width: 9),
                    const Expanded(
                      child: Text(
                        'Đã xóa sản phẩm',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primaryDark,
                      ),
                      onPressed: () => close(true),
                      child: const Text('Hoàn tác'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
    overlay.insert(entry);
    timer = Timer(const Duration(seconds: 2), () => close(false));
    return completer.future;
  }

  List<CartItem> _visibleItemsOf(Cart? cart) {
    if (cart == null) return const [];
    return cart.items
        .where((item) => !_dismissedItemIds.contains(item.id))
        .toList();
  }

  void _toggleSelectAll(List<CartItem> visibleItems, bool selectAll) {
    if (_pendingItemIds.isNotEmpty) return;
    _updateSelection(() {
      _selected.clear();
      if (selectAll) {
        _selected.addAll(visibleItems.map((item) => item.id));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: FutureBuilder<Cart>(
          future: _cartFuture,
          builder: (_, snapshot) {
            final visible = _visibleItemsOf(snapshot.data ?? _cachedCart);
            final quantity = visible.fold<int>(
              0,
              (sum, item) => sum + item.quantity,
            );
            return Text('Giỏ hàng ($quantity)');
          },
        ),
        actions: [
          FutureBuilder<Cart>(
            future: _cartFuture,
            builder: (context, snapshot) {
              final visibleItems = _visibleItemsOf(
                snapshot.data ?? _cachedCart,
              );
              if (visibleItems.isEmpty) {
                return const SizedBox.shrink();
              }

              final busy = _pendingItemIds.isNotEmpty;
              final allSelected = visibleItems.every(
                (item) => _selected.contains(item.id),
              );

              return Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Tooltip(
                  message: allSelected ? 'Bỏ chọn tất cả' : 'Chọn tất cả',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: busy
                        ? null
                        : () => _toggleSelectAll(visibleItems, !allSelected),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Checkbox(
                            value: allSelected,
                            shape: const CircleBorder(),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            onChanged: busy
                                ? null
                                : (value) => _toggleSelectAll(
                                    visibleItems,
                                    value ?? false,
                                  ),
                          ),
                          const SizedBox(width: 2),
                          Text(
                            'Tất cả',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: allSelected
                                  ? AppColors.primary
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: FutureBuilder<Cart>(
        future: _cartFuture,
        builder: (context, snapshot) {
          final cached = _cachedCart;
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData &&
              cached == null) {
            return const CartListSkeleton();
          }

          if (snapshot.hasError) {
            final error = snapshot.error;
            final isAuthError =
                error is ApiException &&
                (error.statusCode == 401 || error.statusCode == 403);
            if (isAuthError || cached == null) {
              final message = error is ApiException
                  ? error.message
                  : 'Không thể tải giỏ hàng';

              return _CartStateMessage(
                icon: Icons.shopping_cart_outlined,
                title: 'Chưa thể mở giỏ hàng',
                message: message,
                actionText: 'Thử lại',
                onActionPressed: _reloadCart,
              );
            }
          }

          final cart = snapshot.data ?? cached;

          if (cart == null) {
            return const SizedBox.shrink();
          }

          final visibleItems = _visibleItemsOf(cart);

          if (visibleItems.isEmpty) {
            return _CartStateMessage(
              icon: Icons.shopping_cart_outlined,
              title: 'Giỏ hàng đang trống',
              message: 'Sản phẩm bạn thêm vào giỏ sẽ xuất hiện tại đây.',
              actionText: 'Tải lại',
              onActionPressed: _reloadCart,
            );
          }

          final selectedVisibleItems = visibleItems
              .where((item) => _selected.contains(item.id))
              .toList();

          return Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async => _reloadCart(),
                  child: ListView.separated(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      16,
                      16,
                      selectedVisibleItems.isNotEmpty ? 24 : 108,
                    ),
                    itemCount: visibleItems.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = visibleItems[index];
                      final isItemBusy = _pendingItemIds.contains(item.id);

                      return Dismissible(
                        key: ValueKey(
                          '${item.id}:${_itemKeyVersions[item.id] ?? 0}',
                        ),
                        direction: isItemBusy
                            ? DismissDirection.none
                            : DismissDirection.endToStart,
                        dismissThresholds: const {
                          DismissDirection.endToStart: 0.35,
                        },
                        onDismissed: (_) => _dismissAndRemoveItem(item, cart),
                        background: const _DeleteBackground(),
                        child: _CartItemCard(
                          busy: isItemBusy,
                          item: item,
                          selected: _selected.contains(item.id),
                          onSelected: (value) => _updateSelection(() {
                            if (value) {
                              _selected.add(item.id);
                            } else {
                              _selected.remove(item.id);
                            }
                          }),
                          onDecrease: item.quantity <= 1
                              ? null
                              : () => _updateQuantity(
                                  cart,
                                  item,
                                  item.quantity - 1,
                                ),
                          onIncrease: () =>
                              _updateQuantity(cart, item, item.quantity + 1),
                          onRemove: () => _dismissAndRemoveItem(item, cart),
                        ),
                      );
                    },
                  ),
                ),
              ),
              if (selectedVisibleItems.isNotEmpty)
                _CartSummary(
                  cart: Cart(
                    id: cart.id,
                    customerId: cart.customerId,
                    items: selectedVisibleItems,
                    totalAmount: selectedVisibleItems.fold<double>(
                      0,
                      (sum, item) => sum + item.lineTotal,
                    ),
                  ),
                  onCheckoutSuccess: () {
                    _updateSelection(_selected.clear);
                    _reloadCart();
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({
    required this.busy,
    required this.item,
    required this.selected,
    required this.onSelected,
    required this.onDecrease,
    required this.onIncrease,
    required this.onRemove,
  });

  final CartItem item;
  final bool busy;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final VoidCallback? onDecrease;
  final VoidCallback onIncrease;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final imageUrl = item.variant.imageUrl ?? item.variant.product.imageUrl;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderMuted),
        boxShadow: AppColors.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Checkbox(
              value: selected,
              shape: const CircleBorder(),
              onChanged: (value) => onSelected(value ?? false),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 84,
                height: 88,
                padding: const EdgeInsets.all(6),
                color: AppColors.surfaceMuted,
                child: imageUrl == null || imageUrl.isEmpty
                    ? const Icon(
                        Icons.shopping_bag_outlined,
                        color: AppColors.primary,
                      )
                    : AppImage(
                        source: imageUrl.startsWith('assets/')
                            ? imageUrl
                            : ApiConfig.resolveMediaUrl(imageUrl),
                        fit: BoxFit.contain,
                        fallback: const Icon(
                          Icons.broken_image_outlined,
                          color: AppColors.primary,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.variant.product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.variant.variantName,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _formatMoney(item.lineTotal),
                      maxLines: 1,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Container(
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.borderMuted),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                constraints: const BoxConstraints.tightFor(
                                  width: 34,
                                  height: 34,
                                ),
                                padding: EdgeInsets.zero,
                                style: IconButton.styleFrom(
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: busy ? null : onDecrease,
                                icon: const Icon(Icons.remove, size: 16),
                                tooltip: 'Giảm số lượng',
                              ),
                              SizedBox(
                                width: 24,
                                child: Text(
                                  item.quantity.toString(),
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ),
                              IconButton(
                                constraints: const BoxConstraints.tightFor(
                                  width: 34,
                                  height: 34,
                                ),
                                padding: EdgeInsets.zero,
                                style: IconButton.styleFrom(
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: busy ? null : onIncrease,
                                icon: const Icon(Icons.add, size: 16),
                                tooltip: 'Tăng số lượng',
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        constraints: const BoxConstraints.tightFor(
                          width: 36,
                          height: 36,
                        ),
                        padding: EdgeInsets.zero,
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: busy ? null : onRemove,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                        ),
                        color: AppColors.textSecondary,
                        tooltip: 'Xóa sản phẩm',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 24),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.delete_outline, color: Colors.white),
          SizedBox(height: 4),
          Text(
            'Xóa',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _CartSummary extends StatelessWidget {
  const _CartSummary({required this.cart, required this.onCheckoutSuccess});

  final Cart cart;
  final VoidCallback onCheckoutSuccess;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.borderMuted)),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Color(0x140F172A),
              blurRadius: 18,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Tạm tính (${cart.items.length} sản phẩm)',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _formatMoney(cart.totalAmount),
                      maxLines: 1,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 132,
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(shape: const StadiumBorder()),
                onPressed: cart.items.isEmpty
                    ? null
                    : () async {
                        final result = await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => CheckoutPage(cart: cart),
                          ),
                        );

                        if (result == true) {
                          onCheckoutSuccess();
                        }
                      },
                child: const FittedBox(child: Text('Thanh toán', maxLines: 1)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartStateMessage extends StatelessWidget {
  const _CartStateMessage({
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
      child: Padding(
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

String _formatMoney(double value) {
  final rounded = value.round().toString();
  final buffer = StringBuffer();

  for (var i = 0; i < rounded.length; i++) {
    final reverseIndex = rounded.length - i;
    buffer.write(rounded[i]);

    if (reverseIndex > 1 && reverseIndex % 3 == 1) {
      buffer.write('.');
    }
  }

  return '${buffer.toString()} đ';
}
