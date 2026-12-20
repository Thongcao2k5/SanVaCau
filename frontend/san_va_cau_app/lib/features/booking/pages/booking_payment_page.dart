import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_page_components.dart';
import '../../../core/widgets/badminton_racket_icon.dart';
import '../../payments/data/payment_api.dart';
import '../../payments/pages/momo_payment_page.dart';
import '../../payments/pages/vnpay_payment_page.dart';
import '../models/booking.dart';

Future<String?> chooseBookingPayment(BuildContext context) =>
    showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text(
          'Thanh toán đặt sân',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        children: [
          _GatewayOptionTile(
            title: 'VNPAY',
            subtitle: 'Cổng thanh toán VNPAY Sandbox',
            icon: Icons.account_balance_rounded,
            color: AppColors.info,
            onTap: () => Navigator.pop(context, 'VNPAY_SANDBOX'),
          ),
          const SizedBox(height: 8),
          _GatewayOptionTile(
            title: 'MoMo',
            subtitle: 'Ví điện tử MoMo Sandbox',
            icon: Icons.account_balance_wallet_rounded,
            color: const Color(0xFFA50064),
            onTap: () => Navigator.pop(context, 'MOMO_SANDBOX'),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              'Thanh toán thử nghiệm Sandbox. Không thu tiền thật.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ),
        ],
      ),
    );

class _GatewayOptionTile extends StatelessWidget {
  const _GatewayOptionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BookingPaymentPage extends StatefulWidget {
  const BookingPaymentPage({
    required this.bookings,
    required this.provider,
    this.paymentApi,
    super.key,
  });
  final List<Booking> bookings;
  final String provider;
  final PaymentApi? paymentApi;

  @override
  State<BookingPaymentPage> createState() => _BookingPaymentPageState();
}

class _BookingPaymentPageState extends State<BookingPaymentPage> {
  late final _api = widget.paymentApi ?? PaymentApi();
  final _paid = <String>{};
  bool _busy = false;
  String? _error;

  String _formatMoney(String value) {
    final digits = (double.tryParse(value) ?? 0).round().toString();
    return '${digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')} đ';
  }

  Future<void> _pay(Booking booking) async {
    if (_busy) return;
    final provider = await chooseBookingPayment(context);
    if (provider == null || !mounted) return;
    await _openPayment(booking, provider);
  }

  Future<void> _openPayment(Booking booking, String provider) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final payment = await _api.createPayment(
        targetType: 'BOOKING',
        targetId: booking.id,
        provider: provider,
      );
      if (!mounted) return;
      final paid =
          payment.status == 'PAID' ||
          await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => provider == 'VNPAY_SANDBOX'
                      ? VnpayPaymentPage(payment: payment)
                      : MomoPaymentPage(payment: payment),
                ),
              ) ==
              true;
      if (mounted && paid) setState(() => _paid.add(booking.id));
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ApiException
              ? error.message
              : 'Không thể mở thanh toán. Vui lòng thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.bookings.isNotEmpty) {
        _openPayment(widget.bookings.first, widget.provider);
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Thanh toán đặt sân')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        const AppPageIntro(
          icon: Icons.payments_rounded,
          title: 'Thanh toán trực tuyến',
          subtitle: 'Lịch đặt đã được lưu. Chỉ ghi nhận đã thanh toán khi cổng thanh toán xác nhận.',
        ),
        if (widget.bookings.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.infoSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.info.withValues(alpha: 0.2),
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: AppColors.info),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Bạn đã chọn nhiều sân. Thanh toán từng lịch đặt bên dưới.',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: AppColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
        for (final booking in widget.bookings)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderMuted),
                boxShadow: AppColors.cardShadow,
              ),
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: BadmintonRacketIcon(size: 26, duotone: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${booking.court.name} • #${booking.id}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatMoney(booking.totalAmount),
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_paid.contains(booking.id))
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.successSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Đã thanh toán',
                        style: TextStyle(
                          color: AppColors.success,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    )
                  else
                    FilledButton(
                      onPressed: _busy ? null : () => _pay(booking),
                      child: const Text('Thanh toán'),
                    ),
                ],
              ),
            ),
          ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: CircularProgressIndicator()),
          ),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Nếu thoát trước khi trả tiền, mở Lịch sử đặt sân để thanh toán tiếp.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
          ),
        ),
      ],
    ),
  );
}
