import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_page_components.dart';
import '../../../core/widgets/app_skeleton.dart';
import '../data/payment_api.dart';
import '../models/payment.dart';
import 'momo_payment_page.dart';
import 'vnpay_payment_page.dart';

class PaymentHistoryPage extends StatefulWidget {
  const PaymentHistoryPage({super.key});

  @override
  State<PaymentHistoryPage> createState() => _PaymentHistoryPageState();
}

class _PaymentHistoryPageState extends State<PaymentHistoryPage> {
  final PaymentApi _paymentApi = PaymentApi();
  late Future<List<Payment>> _paymentsFuture;

  @override
  void initState() {
    super.initState();
    _paymentsFuture = _paymentApi.getMyPayments();
  }

  Future<void> _reload() async {
    final future = _paymentApi.getMyPayments();
    setState(() => _paymentsFuture = future);
    await future;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lịch sử thanh toán')),
      body: FutureBuilder<List<Payment>>(
        future: _paymentsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const ListCardsSkeleton(hasLeadingThumb: false);
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            return AppStateView(
              icon: Icons.receipt_long_outlined,
              title: 'Không thể tải thanh toán',
              message: error is ApiException
                  ? error.message
                  : 'Vui lòng kiểm tra kết nối và thử lại.',
              actionLabel: 'Tải lại',
              onAction: _reload,
            );
          }

          final payments = snapshot.data ?? const <Payment>[];
          if (payments.isEmpty) {
            return AppStateView(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Chưa có giao dịch',
              message:
                  'Các giao dịch của đơn hàng và lịch đặt sẽ xuất hiện ở đây.',
              actionLabel: 'Tải lại',
              onAction: _reload,
            );
          }

          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              itemCount: payments.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) {
                final payment = payments[index];
                final canContinue =
                    [
                      'MOMO_SANDBOX',
                      'VNPAY_SANDBOX',
                    ].contains(payment.provider) &&
                    payment.status != 'PAID';
                return _PaymentCard(
                  payment: payment,
                  onTap: canContinue
                      ? () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  payment.provider == 'VNPAY_SANDBOX'
                                  ? VnpayPaymentPage(payment: payment)
                                  : MomoPaymentPage(payment: payment),
                            ),
                          );
                          if (mounted) _reload();
                        }
                      : null,
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.payment, this.onTap});

  final Payment payment;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (color, softBg, status) = switch (payment.status) {
      'PAID' => (AppColors.success, AppColors.successSoft, 'Đã thanh toán'),
      'FAILED' => (AppColors.primary, AppColors.primarySoft, 'Thất bại'),
      _ => (AppColors.warning, AppColors.warningSoft, 'Chờ thanh toán'),
    };
    final providerLabel = switch (payment.provider) {
      'VNPAY_SANDBOX' => 'VNPay Sandbox',
      'MOMO_SANDBOX' => 'MoMo Sandbox',
      'CASH' => 'Tiền mặt',
      _ => payment.provider,
    };
    final isOrder = payment.targetType == 'ORDER';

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
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: softBg,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    isOrder
                        ? Icons.shopping_bag_outlined
                        : Icons.sports_tennis_rounded,
                    color: color,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${isOrder ? 'Đơn hàng' : 'Lịch đặt'} #${payment.targetId}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        payment.transactionRef ?? 'Giao dịch #${payment.id}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: softBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              status,
                              style: TextStyle(
                                color: color,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              providerLabel,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _formatMoney(payment.amount),
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    if (onTap != null) ...[
                      const SizedBox(height: 4),
                      const Text(
                        'Tiếp tục →',
                        style: TextStyle(
                          color: AppColors.info,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatMoney(String value) {
    final digits = (double.tryParse(value) ?? 0).round().toString();
    return '${digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')} đ';
  }
}
