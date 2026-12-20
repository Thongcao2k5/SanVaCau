import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_page_components.dart';
import '../../../core/widgets/app_skeleton.dart';
import '../../addresses/data/vietnam_address_api.dart';
import '../../addresses/models/customer_address.dart';
import '../../addresses/widgets/vietnam_administrative_picker.dart';
import '../../addresses/pages/address_list_page.dart';
import '../../auth/data/auth_api.dart';
import '../../branches/data/branch_api.dart';
import '../../branches/models/branch.dart';
import '../../cart/models/cart.dart';
import '../../payments/data/payment_api.dart';
import '../../vouchers/data/voucher_api.dart';
import '../../vouchers/models/voucher_quote.dart';
import '../data/fulfillment_api.dart';
import '../data/order_api.dart';
import '../models/order.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({
    required this.cart,
    this.buyNowProductVariantId,
    this.buyNowQuantity,
    this.branchApi,
    this.orderApi,
    this.fulfillmentApi,
    this.paymentApi,
    this.voucherApi,
    this.vietnamAddressApi,
    this.authApi,
    this.addressPicker,
    super.key,
  });

  final Cart cart;
  final String? buyNowProductVariantId;
  final int? buyNowQuantity;
  final BranchApi? branchApi;
  final OrderApi? orderApi;
  final FulfillmentApi? fulfillmentApi;
  final PaymentApi? paymentApi;
  final VoucherApi? voucherApi;
  final VietnamAddressApi? vietnamAddressApi;
  final AuthApi? authApi;
  final Future<CustomerAddress?> Function(BuildContext context)? addressPicker;

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  late final BranchApi _branchApi;
  late final OrderApi _orderApi;
  late final FulfillmentApi _fulfillmentApi;
  late final PaymentApi _paymentApi;
  late final VoucherApi _voucherApi;
  AuthApi? _authApi;

  final TextEditingController _voucherController = TextEditingController();
  TextEditingController? _streetController;
  TextEditingController? _recipientController;
  TextEditingController? _phoneController;

  late Future<List<Branch>> _branchesFuture;
  List<Branch>? _cachedBranches;
  Branch? _selectedBranch;
  String _fulfillmentType = 'PICKUP';
  CustomerAddress? _selectedAddress;
  String? _selectedProvinceName;
  String? _selectedCommuneName;

  VoucherQuote? _voucherQuote;
  bool _isValidatingVoucher = false;
  bool _isSubmitting = false;

  TextEditingController get _streetCtrl =>
      _streetController ??= TextEditingController();
  TextEditingController get _recipientCtrl =>
      _recipientController ??= TextEditingController();
  TextEditingController get _phoneCtrl =>
      _phoneController ??= TextEditingController();
  AuthApi get _resolvedAuthApi => _authApi ??= widget.authApi ?? AuthApi();

  @override
  void initState() {
    super.initState();
    _branchApi = widget.branchApi ?? BranchApi();
    _orderApi = widget.orderApi ?? OrderApi();
    _fulfillmentApi = widget.fulfillmentApi ?? FulfillmentApi();
    _paymentApi = widget.paymentApi ?? PaymentApi();
    _voucherApi = widget.voucherApi ?? VoucherApi();
    _loadLocalStage();
    _branchesFuture = _loadBranches();
    _prefillRecipientFromProfile();
  }

  void _loadLocalStage() {
    _branchApi.getCachedBranches().then((cached) {
      if (cached != null && cached.isNotEmpty && mounted) {
        setState(() {
          _cachedBranches = cached;
          _selectedBranch ??= cached.first;
        });
      }
    });
  }

  Future<List<Branch>> _loadBranches() async {
    final branches = await _branchApi.getBranches();
    if (mounted && branches.isNotEmpty && _selectedBranch == null) {
      setState(() => _selectedBranch = branches.first);
    }
    return branches;
  }

  void _prefillRecipientFromProfile() {
    _resolvedAuthApi.readCachedProfile().then((user) {
      if (!mounted || user == null) return;
      if (_recipientCtrl.text.trim().isEmpty &&
          user.fullName.trim().isNotEmpty) {
        _recipientCtrl.text = user.fullName.trim();
      }
      if (_phoneCtrl.text.trim().isEmpty &&
          (user.phone?.trim().isNotEmpty ?? false)) {
        _phoneCtrl.text = user.phone!.trim();
      }
    });
  }

  @override
  void dispose() {
    _voucherController.dispose();
    _streetController?.dispose();
    _recipientController?.dispose();
    _phoneController?.dispose();
    super.dispose();
  }

  void _reloadBranches() {
    setState(() {
      _branchesFuture = _loadBranches();
    });
  }

  bool get _hasValidCustomAddress =>
      (_selectedProvinceName?.trim().isNotEmpty ?? false) &&
      (_selectedCommuneName?.trim().isNotEmpty ?? false) &&
      _streetCtrl.text.trim().isNotEmpty &&
      _recipientCtrl.text.trim().isNotEmpty &&
      _phoneCtrl.text.trim().isNotEmpty;

  bool _canSubmit(Branch? resolvedBranch) {
    if (_isSubmitting || resolvedBranch == null) return false;
    if (_fulfillmentType == 'DELIVERY') {
      return _selectedAddress != null || _hasValidCustomAddress;
    }
    return true;
  }

  Future<void> _submitOrder(Branch? resolvedBranch) async {
    if (resolvedBranch == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Vui lòng chọn cơ sở')));
      return;
    }

    if (_fulfillmentType == 'DELIVERY' &&
        _selectedAddress == null &&
        !_hasValidCustomAddress) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vui lòng chọn địa chỉ hoặc điền đủ Tỉnh/TP, Phường/Xã, số nhà tên đường và thông tin người nhận',
          ),
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    Order? createdOrder;
    try {
      createdOrder = await _orderApi.createOrder(
        branchId: resolvedBranch.id,
        productVariantId: widget.buyNowProductVariantId,
        quantity: widget.buyNowQuantity,
        cartItemIds: widget.buyNowProductVariantId == null
            ? widget.cart.items.map((item) => item.id).toList()
            : null,
      );

      if (_fulfillmentType == 'DELIVERY') {
        if (_selectedAddress != null) {
          await _fulfillmentApi.createDelivery(
            orderId: createdOrder.id,
            addressId: _selectedAddress!.id,
          );
        } else {
          await _fulfillmentApi.createCustomDelivery(
            orderId: createdOrder.id,
            recipientName: _recipientCtrl.text.trim(),
            phone: _phoneCtrl.text.trim(),
            addressLine: _streetCtrl.text.trim(),
            ward: _selectedCommuneName!.trim(),
            city: _selectedProvinceName!.trim(),
          );
        }
      } else {
        await _fulfillmentApi.createPickup(orderId: createdOrder.id);
      }

      if (_voucherQuote != null) {
        await _voucherApi.applyOrderVoucher(
          code: _voucherQuote!.code,
          orderId: createdOrder.id,
          amount: widget.cart.totalAmount,
        );
      }

      await _paymentApi.createPayment(
        targetType: 'ORDER',
        targetId: createdOrder.id,
        provider: 'CASH',
      );
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          icon: Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppColors.successSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              color: AppColors.success,
              size: 32,
            ),
          ),
          title: const Text(
            'Đặt hàng thành công',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Text(
            _fulfillmentType == 'DELIVERY'
                ? 'Đơn hàng đã được ghi nhận. Bạn sẽ thanh toán tiền mặt khi nhận hàng.'
                : 'Đơn hàng đã được ghi nhận. Bạn sẽ thanh toán tiền mặt khi nhận tại cơ sở.',
            textAlign: TextAlign.center,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  Navigator.of(context).pop();
                },
                child: const Text('Hoàn tất'),
              ),
            ),
          ],
        ),
      );

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on ApiException catch (e) {
      if (mounted) {
        if (createdOrder != null) {
          await showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Đơn hàng đã được tạo'),
              content: Text(
                'Đơn #${createdOrder!.id} đã được tạo nhưng bước giao nhận hoặc thanh toán chưa hoàn tất. ${e.message} Bạn có thể xem đơn hàng hoặc tiếp tục giao dịch trong Lịch sử thanh toán.',
              ),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Đã hiểu'),
                ),
              ],
            ),
          );
          if (mounted) Navigator.of(context).pop(true);
        } else if (e.statusCode == 401) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Vui lòng đăng nhập để đặt hàng')),
          );
        } else {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.message)));
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Có lỗi xảy ra, vui lòng thử lại')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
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

  Future<void> _selectAddress() async {
    final address = widget.addressPicker != null
        ? await widget.addressPicker!(context)
        : await Navigator.of(context).push<CustomerAddress>(
            MaterialPageRoute(
              builder: (_) => const AddressListPage(selectionMode: true),
            ),
          );
    if (address != null && mounted) {
      setState(() => _selectedAddress = address);
    }
  }

  Future<void> _validateVoucher() async {
    final code = _voucherController.text.trim();
    if (code.isEmpty || _isValidatingVoucher) return;
    setState(() => _isValidatingVoucher = true);
    try {
      final quote = await _voucherApi.validateOrderVoucher(
        code: code,
        amount: widget.cart.totalAmount,
      );
      if (!mounted) return;
      setState(() => _voucherQuote = quote);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Đã áp dụng mã giảm giá')));
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _voucherQuote = null);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _isValidatingVoucher = false);
    }
  }

  void _clearVoucher() {
    setState(() {
      _voucherQuote = null;
      _voucherController.clear();
    });
  }

  double get _discountAmount => _voucherQuote?.discountAmount ?? 0;

  double get _payableAmount =>
      widget.cart.totalAmount -
      _discountAmount +
      (_fulfillmentType == 'DELIVERY' ? 30000 : 0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Thanh toán')),
      body: FutureBuilder<List<Branch>>(
        future: _branchesFuture,
        builder: (context, snapshot) {
          final cached = _cachedBranches;
          if (snapshot.connectionState == ConnectionState.waiting &&
              cached == null) {
            return const ListCardsSkeleton(
              itemCount: 3,
              hasLeadingThumb: false,
            );
          }

          if (snapshot.hasError && cached == null) {
            final error = snapshot.error;
            final message = error is ApiException
                ? error.message
                : 'Không thể tải danh sách cơ sở';

            return AppStateView(
              icon: Icons.wifi_off_outlined,
              title: 'Có lỗi xảy ra',
              message: message,
              actionLabel: 'Thử lại',
              onAction: _reloadBranches,
            );
          }

          final branches = snapshot.data ?? cached ?? [];
          final resolvedBranch =
              _selectedBranch ?? (branches.isNotEmpty ? branches.first : null);
          final totalQty = widget.cart.items.fold<int>(
            0,
            (sum, item) => sum + item.quantity,
          );

          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  children: [
                    _CheckoutSection(
                      icon: Icons.shopping_bag_rounded,
                      iconColor: AppColors.ink,
                      iconBg: AppColors.surfaceMuted,
                      title: 'Sản phẩm đặt mua',
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$totalQty sản phẩm',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      child: Column(
                        children: [
                          for (
                            var i = 0;
                            i < widget.cart.items.length;
                            i++
                          ) ...[
                            _OrderSummaryRow(
                              item: widget.cart.items[i],
                              priceText: _formatMoney(
                                widget.cart.items[i].lineTotal,
                              ),
                            ),
                            if (i < widget.cart.items.length - 1)
                              const Divider(
                                height: 1,
                                indent: 16,
                                endIndent: 16,
                              ),
                          ],
                          if (_voucherQuote != null) ...[
                            const Divider(height: 1),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Giảm giá',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '-${_formatMoney(_discountAmount)}',
                                    style: const TextStyle(
                                      color: AppColors.success,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _CheckoutSection(
                      icon: Icons.local_shipping_rounded,
                      iconColor: AppColors.info,
                      iconBg: AppColors.infoSoft,
                      title: 'Hình thức nhận hàng',
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(
                                value: 'PICKUP',
                                icon: Icon(Icons.storefront_outlined),
                                label: Text('Tại cửa hàng'),
                              ),
                              ButtonSegment(
                                value: 'DELIVERY',
                                icon: Icon(Icons.local_shipping_outlined),
                                label: Text('Giao tận nơi'),
                              ),
                            ],
                            selected: {_fulfillmentType},
                            onSelectionChanged: (selection) {
                              setState(() {
                                _fulfillmentType = selection.first;
                              });
                            },
                          ),
                          if (_fulfillmentType == 'PICKUP') ...[
                            const SizedBox(height: 14),
                            const Text(
                              'Chọn cửa hàng nhận đơn',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.borderMuted,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: branches.isEmpty
                                  ? const Padding(
                                      padding: EdgeInsets.all(14),
                                      child: Text(
                                        'Không có cửa hàng khả dụng lúc này.',
                                      ),
                                    )
                                  : Column(
                                      children: [
                                        for (
                                          var i = 0;
                                          i < branches.length;
                                          i++
                                        ) ...[
                                          _BranchChoiceRow(
                                            branch: branches[i],
                                            selected:
                                                resolvedBranch?.id ==
                                                branches[i].id,
                                            onTap: () => setState(
                                              () =>
                                                  _selectedBranch = branches[i],
                                            ),
                                          ),
                                          if (i < branches.length - 1)
                                            const Divider(
                                              height: 1,
                                              indent: 52,
                                            ),
                                        ],
                                      ],
                                    ),
                            ),
                          ] else ...[
                            const SizedBox(height: 14),
                            Material(
                              color: AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(14),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: _selectAddress,
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.borderMuted,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: AppColors.primarySoft,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.location_on_outlined,
                                          color: AppColors.primary,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: _selectedAddress == null
                                            ? const Text(
                                                'Chọn địa chỉ nhận hàng',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              )
                                            : Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    '${_selectedAddress!.recipientName} · ${_selectedAddress!.phone}',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Text(
                                                    _selectedAddress!
                                                        .fullAddress,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      color: AppColors
                                                          .textSecondary,
                                                      fontSize: 12.5,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                      ),
                                      if (_selectedAddress != null)
                                        IconButton(
                                          tooltip: 'Bỏ địa chỉ đã chọn',
                                          onPressed: () => setState(
                                            () => _selectedAddress = null,
                                          ),
                                          icon: const Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                          ),
                                        )
                                      else
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          color: AppColors.textSecondary,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (_selectedAddress == null) ...[
                              const SizedBox(height: 14),
                              const Text(
                                'Hoặc nhập địa chỉ giao hàng mới (Việt Nam)',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              VietnamAdministrativeFields(
                                vietnamAddressApi: widget.vietnamAddressApi,
                                initialProvinceName: _selectedProvinceName,
                                initialCommuneName: _selectedCommuneName,
                                onChanged: (selection) {
                                  setState(() {
                                    _selectedProvinceName =
                                        selection.provinceName;
                                    _selectedCommuneName =
                                        selection.communeName;
                                  });
                                },
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _streetCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Số nhà, tên đường',
                                  hintText: 'Ví dụ: 12 Nguyễn Trãi',
                                  prefixIcon: Icon(Icons.home_outlined),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _recipientCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Tên người nhận',
                                  prefixIcon: Icon(Icons.person_outline),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _phoneCtrl,
                                keyboardType: TextInputType.phone,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Số điện thoại nhận hàng',
                                  prefixIcon: Icon(Icons.phone_outlined),
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceMuted,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Phí giao hàng',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '30.000 đ',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _CheckoutSection(
                      icon: Icons.local_offer_rounded,
                      iconColor: AppColors.warning,
                      iconBg: AppColors.warningSoft,
                      title: 'Mã giảm giá',
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _voucherController,
                                  enabled:
                                      !_isValidatingVoucher &&
                                      _voucherQuote == null,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) => _validateVoucher(),
                                  decoration: const InputDecoration(
                                    hintText: 'Nhập mã voucher',
                                    prefixIcon: Icon(
                                      Icons.local_offer_outlined,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              if (_voucherQuote == null)
                                SizedBox(
                                  height: 48,
                                  child: FilledButton(
                                    onPressed: _isValidatingVoucher
                                        ? null
                                        : _validateVoucher,
                                    child: _isValidatingVoucher
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppColors.onPrimary,
                                            ),
                                          )
                                        : const Text('Áp dụng'),
                                  ),
                                )
                              else
                                IconButton.filledTonal(
                                  tooltip: 'Bỏ voucher',
                                  onPressed: _clearVoucher,
                                  icon: const Icon(Icons.close_rounded),
                                  style: IconButton.styleFrom(
                                    backgroundColor: AppColors.surfaceMuted,
                                  ),
                                ),
                            ],
                          ),
                          if (_voucherQuote != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.successSoft,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.success.withValues(
                                    alpha: 0.28,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppColors.success,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _voucherQuote!.title.isEmpty
                                              ? _voucherQuote!.code
                                              : _voucherQuote!.title,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Giảm ${_formatMoney(_discountAmount)}',
                                          style: const TextStyle(
                                            color: AppColors.success,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _CheckoutSection(
                      icon: Icons.payments_rounded,
                      iconColor: AppColors.success,
                      iconBg: AppColors.successSoft,
                      title: 'Phương thức thanh toán',
                      padding: const EdgeInsets.all(16),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.24),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(
                                Icons.payments_outlined,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Tiền mặt',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Thanh toán tiền mặt khi nhận hàng.',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.check_circle_rounded,
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(top: BorderSide(color: AppColors.borderMuted)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x120F172A),
                      blurRadius: 16,
                      offset: Offset(0, -4),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Tổng cộng',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: AppColors.textSecondary),
                              ),
                              Text(
                                _formatMoney(_payableAmount),
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w900,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 148,
                          height: 50,
                          child: FilledButton(
                            onPressed: _canSubmit(resolvedBranch)
                                ? () => _submitOrder(resolvedBranch)
                                : null,
                            child: _isSubmitting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation(
                                        AppColors.onPrimary,
                                      ),
                                    ),
                                  )
                                : const Text('Đặt hàng'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CheckoutSection extends StatelessWidget {
  const _CheckoutSection({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.child,
    this.trailing,
    this.padding = EdgeInsets.zero,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderMuted),
        boxShadow: AppColors.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icon, size: 18, color: iconColor),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

class _BranchChoiceRow extends StatelessWidget {
  const _BranchChoiceRow({
    required this.branch,
    required this.selected,
    required this.onTap,
  });

  final Branch branch;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        color: selected ? AppColors.primarySoft.withValues(alpha: 0.65) : null,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? AppColors.primary : AppColors.textSecondary,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    branch.name,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    branch.address,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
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

class _OrderSummaryRow extends StatelessWidget {
  const _OrderSummaryRow({required this.item, required this.priceText});

  final CartItem item;
  final String priceText;

  @override
  Widget build(BuildContext context) {
    final imageUrl =
        item.variant.imageUrl ?? item.variant.product.imageUrl ?? '';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderMuted),
              ),
              child: imageUrl.isEmpty
                  ? const Icon(
                      Icons.shopping_bag_outlined,
                      color: AppColors.primary,
                      size: 22,
                    )
                  : AppImage(
                      source: imageUrl,
                      width: 52,
                      height: 52,
                      fit: BoxFit.contain,
                      fallback: const Icon(
                        Icons.shopping_bag_outlined,
                        color: AppColors.primary,
                        size: 22,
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
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${item.variant.variantName} • x${item.quantity}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            priceText,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}
