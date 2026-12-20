import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../core/network/api_client.dart';
import '../../../core/constants/api_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_skeleton.dart';
import '../../../core/widgets/badminton_racket_icon.dart';
import '../../admin/pages/admin_dashboard_page.dart';
import '../../addresses/pages/address_list_page.dart';
import '../../booking/pages/booking_history_page.dart';
import '../../favorites/pages/favorites_page.dart';
import '../../help/pages/help_center_page.dart';
import '../../notifications/data/notification_api.dart';
import '../../notifications/pages/notifications_page.dart';
import '../../orders/pages/order_history_page.dart';
import '../../payments/pages/payment_history_page.dart';
import '../../reviews/pages/my_reviews_page.dart';
import '../../support/pages/support_ticket_list_page.dart';
import '../data/auth_api.dart';
import '../widgets/auth_primary_button.dart';
import '../models/auth_user.dart';
import 'change_password_page.dart';
import 'forgot_password_page.dart';
import 'profile_edit_page.dart';
import 'registration_otp_page.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({
    super.key,
    this.authApi,
    this.notificationApi,
    this.notificationsPage,
    this.myReviewsPage,
    this.adminDashboardPage,
    this.changePasswordPage,
    this.returnAfterAuthentication = false,
    this.onSessionChanged,
  });

  final AuthApi? authApi;
  final NotificationApi? notificationApi;
  final Widget? notificationsPage;
  final Widget? myReviewsPage;
  final Widget? adminDashboardPage;
  final Widget? changePasswordPage;
  final bool returnAfterAuthentication;
  final VoidCallback? onSessionChanged;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  late final AuthApi _authApi;
  late final NotificationApi _notificationApi;
  Future<AuthUser?>? _profileFuture;
  AuthUser? _cachedUser;
  int? _unreadNotificationCount;
  bool _isLoggingOut = false;

  @override
  void initState() {
    super.initState();
    _authApi = widget.authApi ?? AuthApi();
    _notificationApi = widget.notificationApi ?? NotificationApi();
    _loadLocalStage();
    _loadProfile();
  }

  void _loadLocalStage() {
    _authApi.readCachedProfile().then((cached) {
      if (cached != null && mounted && _cachedUser == null) {
        setState(() => _cachedUser = cached);
      }
    });
    _notificationApi.getCachedUnreadCount().then((count) {
      if (count != null && mounted && _unreadNotificationCount == null) {
        setState(() => _unreadNotificationCount = count);
      }
    });
  }

  void _loadProfile() {
    setState(() {
      _profileFuture = _fetchProfile();
    });
  }

  Future<AuthUser?> _fetchProfile() async {
    try {
      final user = await _authApi.getProfile();
      if (!user.mustChangePassword) {
        _loadUnreadNotificationCount().ignore();
      }
      return user;
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await _authApi.logout();
        return null;
      }
      rethrow;
    }
  }

  Future<void> _loadUnreadNotificationCount() async {
    try {
      final count = await _notificationApi.getUnreadCount();
      if (mounted) {
        setState(() => _unreadNotificationCount = count);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _unreadNotificationCount = null);
      }
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => widget.notificationsPage ?? const NotificationsPage(),
      ),
    );
    if (mounted) {
      await _loadUnreadNotificationCount();
    }
  }

  void _openMyReviews() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => widget.myReviewsPage ?? const MyReviewsPage(),
      ),
    );
  }

  void _reloadProfile() {
    _loadProfile();
  }

  void _onAuthSuccess() {
    if (!mounted) return;
    if (widget.returnAfterAuthentication) {
      Navigator.of(context).pop(true);
    } else if (widget.onSessionChanged != null) {
      widget.onSessionChanged!();
    } else {
      _reloadProfile();
    }
  }

  Future<void> _logout() async {
    if (_isLoggingOut) return;
    setState(() {
      _isLoggingOut = true;
      _cachedUser = null;
      _profileFuture = Future<AuthUser?>.value();
      _unreadNotificationCount = null;
    });
    try {
      await _authApi.logout();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      widget.onSessionChanged?.call();
      if (messenger != null && messenger.mounted) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Đã đăng xuất tài khoản thành công'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoggingOut = false);
      }
    }
  }

  Future<void> _openRequiredPasswordChange() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            widget.changePasswordPage ?? ChangePasswordPage(authApi: _authApi),
      ),
    );
    if (changed == true && mounted) {
      if (widget.onSessionChanged != null) {
        widget.onSessionChanged!();
      } else {
        _reloadProfile();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.returnAfterAuthentication
              ? 'Đăng nhập để đặt sân'
              : 'Tài khoản',
        ),
        actions: [
          IconButton(
            tooltip: 'Trợ giúp',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const HelpCenterPage()),
              );
            },
            icon: const Icon(Icons.help_outline),
          ),
        ],
      ),
      body: FutureBuilder<AuthUser?>(
        future: _profileFuture,
        builder: (context, snapshot) {
          final activeUser = snapshot.connectionState == ConnectionState.done
              ? (snapshot.hasError ? _cachedUser : snapshot.data)
              : (snapshot.data ?? _cachedUser);

          if (snapshot.connectionState == ConnectionState.waiting &&
              activeUser == null) {
            return const ListCardsSkeleton(
              itemCount: 4,
              hasLeadingThumb: false,
            );
          }

          if (activeUser != null) {
            if (activeUser.mustChangePassword) {
              return _PasswordChangeRequiredView(
                onChangePassword: _openRequiredPasswordChange,
                onLogout: _logout,
              );
            }
            return _ProfileView(
              user: activeUser,
              onLogout: _logout,
              onEditSuccess: _reloadProfile,
              unreadNotificationCount: _unreadNotificationCount,
              onOpenNotifications: _openNotifications,
              onOpenMyReviews: _openMyReviews,
              adminDashboardPage: widget.adminDashboardPage,
            );
          }

          return _AuthForm(authApi: _authApi, onAuthSuccess: _onAuthSuccess);
        },
      ),
    );
  }
}

class _PasswordChangeRequiredView extends StatelessWidget {
  const _PasswordChangeRequiredView({
    required this.onChangePassword,
    required this.onLogout,
  });

  final VoidCallback onChangePassword;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.password_outlined,
                  size: 48,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  'Bạn cần đổi mật khẩu',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Hãy đổi mật khẩu tạm thời trước khi sử dụng tài khoản.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: onChangePassword,
                  child: const Text('Đổi mật khẩu ngay'),
                ),
                TextButton(onPressed: onLogout, child: const Text('Đăng xuất')),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileView extends StatelessWidget {
  const _ProfileView({
    required this.user,
    required this.onLogout,
    required this.onEditSuccess,
    required this.unreadNotificationCount,
    required this.onOpenNotifications,
    required this.onOpenMyReviews,
    this.adminDashboardPage,
  });

  final AuthUser user;
  final VoidCallback onLogout;
  final VoidCallback onEditSuccess;
  final int? unreadNotificationCount;
  final VoidCallback onOpenNotifications;
  final VoidCallback onOpenMyReviews;
  final Widget? adminDashboardPage;

  @override
  Widget build(BuildContext context) {
    final roleLabel = switch (user.role) {
      'ADMIN' => 'Quản trị viên',
      'BRANCH_MANAGER' => 'Quản lý chi nhánh',
      'STAFF' => 'Nhân viên',
      _ => 'Khách hàng',
    };

    Future<void> openEditProfile() async {
      final result = await Navigator.of(context).push(
        MaterialPageRoute(builder: (context) => ProfileEditPage(user: user)),
      );
      if (result == true) onEditSuccess();
    }

    String initials(String name) {
      final parts = name
          .trim()
          .split(RegExp(r'\s+'))
          .where((p) => p.isNotEmpty)
          .toList();
      if (parts.isEmpty) return 'SC';
      if (parts.length == 1) return parts.first[0].toUpperCase();
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 128),
      children: [
        Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.ink, Color(0xFF232836), Color(0xFF5B161E)],
              stops: [0.0, 0.62, 1.0],
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [
              BoxShadow(
                color: Color(0x240F172A),
                blurRadius: 20,
                offset: Offset(0, 8),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned(
                right: -18,
                top: -18,
                child: Transform.rotate(
                  angle: -0.25,
                  child: BadmintonRacketIcon(
                    size: 112,
                    color: Colors.white.withValues(alpha: 0.05),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.38),
                                  width: 1.5,
                                ),
                              ),
                              child: CircleAvatar(
                                radius: 28,
                                backgroundColor: AppColors.primarySoft,
                                backgroundImage:
                                    user.avatarUrl != null &&
                                        user.avatarUrl!.isNotEmpty
                                    ? NetworkImage(
                                        ApiConfig.resolveMediaUrl(
                                          user.avatarUrl,
                                        ),
                                      )
                                    : null,
                                child:
                                    user.avatarUrl == null ||
                                        user.avatarUrl!.isEmpty
                                    ? Text(
                                        initials(user.fullName),
                                        style: const TextStyle(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 17,
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                            Positioned(
                              right: 1,
                              bottom: 1,
                              child: Container(
                                width: 13,
                                height: 13,
                                decoration: BoxDecoration(
                                  color: AppColors.success,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.ink,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user.email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Colors.white.withValues(
                                        alpha: 0.74,
                                      ),
                                    ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  _ProfileChip(
                                    icon: Icons.verified_user_outlined,
                                    label: roleLabel,
                                  ),
                                  if (user.phone != null &&
                                      user.phone!.isNotEmpty)
                                    _ProfileChip(
                                      icon: Icons.phone_outlined,
                                      label: user.phone!,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton.filledTonal(
                          tooltip: 'Chỉnh sửa hồ sơ',
                          onPressed: openEditProfile,
                          icon: const Icon(Icons.edit_outlined, size: 19),
                          style: IconButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.1),
                        ),
                      ),
                      child: Row(
                        children: [
                          _HeroShortcut(
                            icon: Icons.calendar_month_rounded,
                            label: 'Lịch sân',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (context) =>
                                      const BookingHistoryPage(),
                                ),
                              );
                            },
                          ),
                          Container(
                            width: 1,
                            height: 22,
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                          _HeroShortcut(
                            icon: Icons.receipt_long_rounded,
                            label: 'Đơn hàng',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (context) =>
                                      const OrderHistoryPage(),
                                ),
                              );
                            },
                          ),
                          Container(
                            width: 1,
                            height: 22,
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                          _HeroShortcut(
                            icon: Icons.favorite_rounded,
                            label: 'Yêu thích',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (context) => const FavoritesPage(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_isInternalRole(user.role)) ...[
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFFF5F5), AppColors.surface],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.24),
              ),
              boxShadow: AppColors.cardShadow,
            ),
            clipBehavior: Clip.antiAlias,
            child: Material(
              color: Colors.transparent,
              child: _AccountMenuTile(
                icon: Icons.admin_panel_settings_outlined,
                title: 'Quản trị hệ thống',
                subtitle: 'Mở bảng điều khiển vận hành & thống kê',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          adminDashboardPage ?? const AdminDashboardPage(),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
        const SizedBox(height: 20),
        _AccountMenuGroup(
          title: 'Tài khoản',
          children: [
            _AccountMenuTile(
              icon: Icons.password_outlined,
              title: 'Đổi mật khẩu',
              subtitle: 'Cập nhật mật khẩu bảo vệ tài khoản',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const ChangePasswordPage(),
                  ),
                );
              },
            ),
            _AccountMenuTile(
              icon: Icons.location_on_outlined,
              title: 'Địa chỉ của tôi',
              subtitle: 'Quản lý địa chỉ nhận hàng mặc định',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => const AddressListPage(),
                  ),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 18),
        _AccountMenuGroup(
          title: 'Hoạt động của tôi',
          children: [
            _AccountMenuTile(
              icon: Icons.calendar_month_outlined,
              title: 'Lịch đặt sân của tôi',
              subtitle: 'Xem lịch sân, giờ chơi & trạng thái',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const BookingHistoryPage(),
                  ),
                );
              },
            ),
            _AccountMenuTile(
              icon: Icons.receipt_long_outlined,
              title: 'Đơn hàng của tôi',
              subtitle: 'Theo dõi giao hàng & nhận tại chi nhánh',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const OrderHistoryPage(),
                  ),
                );
              },
            ),
            _AccountMenuTile(
              icon: Icons.payments_outlined,
              title: 'Lịch sử thanh toán',
              subtitle: 'Giao dịch tiền mặt, VNPAY & MoMo',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => const PaymentHistoryPage(),
                  ),
                );
              },
            ),
            _AccountMenuTile(
              icon: Icons.rate_review_outlined,
              title: 'Đánh giá của tôi',
              subtitle: 'Nhận xét sản phẩm & sân đã trải nghiệm',
              onTap: onOpenMyReviews,
            ),
          ],
        ),
        const SizedBox(height: 18),
        _AccountMenuGroup(
          title: 'Tiện ích',
          children: [
            _AccountMenuTile(
              icon: Icons.notifications_outlined,
              title: 'Thông báo của tôi',
              subtitle: 'Tin nhắn hệ thống & cập nhật đơn/sân',
              badgeCount: unreadNotificationCount,
              onTap: onOpenNotifications,
            ),
            _AccountMenuTile(
              icon: Icons.favorite_border,
              title: 'Yêu thích của tôi',
              subtitle: 'Sản phẩm & chi nhánh bạn đã lưu',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const FavoritesPage(),
                  ),
                );
              },
            ),
            _AccountMenuTile(
              icon: Icons.forum_outlined,
              title: 'Yêu cầu hỗ trợ',
              subtitle: 'Gửi phản hồi & trao đổi với hỗ trợ viên',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => const SupportTicketListPage(),
                  ),
                );
              },
            ),
            _AccountMenuTile(
              icon: Icons.support_agent_outlined,
              title: 'Trợ giúp & chính sách',
              subtitle: 'Câu hỏi thường gặp, liên hệ & điều khoản',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const HelpCenterPage(),
                  ),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 20),
        FilledButton.tonalIcon(
          onPressed: onLogout,
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Đăng xuất'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            backgroundColor: const Color(0xFFFFF1F2),
            foregroundColor: Theme.of(context).colorScheme.error,
            side: BorderSide(
              color: Theme.of(context).colorScheme.error.withValues(alpha: 0.2),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      ],
    );
  }
}

bool _isInternalRole(String role) {
  return const {'ADMIN', 'BRANCH_MANAGER', 'STAFF'}.contains(role);
}

class _HeroShortcut extends StatelessWidget {
  const _HeroShortcut({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: Colors.white),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountMenuTile extends StatelessWidget {
  const _AccountMenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.badgeCount,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final int? badgeCount;

  @override
  Widget build(BuildContext context) {
    final iconColors = _menuColors(icon);
    return ListTile(
      minTileHeight: 62,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: iconColors.$2,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: iconColors.$1, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
          fontSize: 14.5,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11.5,
              ),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badgeCount != null && badgeCount! > 0) ...[
            Badge.count(
              count: badgeCount!,
              backgroundColor: AppColors.primary,
              textColor: AppColors.onPrimary,
            ),
            const SizedBox(width: 8),
          ],
          Container(
            width: 26,
            height: 26,
            decoration: const BoxDecoration(
              color: AppColors.surfaceMuted,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}

class _AccountMenuGroup extends StatelessWidget {
  const _AccountMenuGroup({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 10),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 16,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        Container(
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
              children: [
                for (var index = 0; index < children.length; index++) ...[
                  children[index],
                  if (index < children.length - 1)
                    const Divider(height: 1, indent: 68),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileChip extends StatelessWidget {
  const _ProfileChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.9)),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

(Color, Color) _menuColors(IconData icon) {
  if (icon == Icons.calendar_month_outlined ||
      icon == Icons.notifications_outlined) {
    return (AppColors.info, AppColors.infoSoft);
  }
  if (icon == Icons.favorite_border || icon == Icons.rate_review_outlined) {
    return (AppColors.primary, AppColors.primarySoft);
  }
  if (icon == Icons.payments_outlined || icon == Icons.location_on_outlined) {
    return (AppColors.success, AppColors.successSoft);
  }
  if (icon == Icons.receipt_long_outlined || icon == Icons.forum_outlined) {
    return (AppColors.warning, AppColors.warningSoft);
  }
  return (AppColors.textSecondary, AppColors.surfaceMuted);
}

class _AuthForm extends StatefulWidget {
  const _AuthForm({required this.authApi, required this.onAuthSuccess});

  final AuthApi authApi;
  final VoidCallback onAuthSuccess;

  @override
  State<_AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends State<_AuthForm> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isRegisterMode = false;
  bool _isSubmitting = false;
  bool _showPassword = false;
  String? _errorMessage;

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Nhập email';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Email không đúng định dạng';
    }
    return null;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _fullNameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      if (_isRegisterMode) {
        await widget.authApi.requestRegistrationOtp(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          fullName: _fullNameController.text.trim(),
          phone: _phoneController.text.trim(),
        );
        if (!mounted) return;
        final verified = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => RegistrationOtpPage(
              authApi: widget.authApi,
              email: _emailController.text.trim(),
              password: _passwordController.text,
              fullName: _fullNameController.text.trim(),
              phone: _phoneController.text.trim().isEmpty
                  ? null
                  : _phoneController.text.trim(),
            ),
          ),
        );
        if (verified != true) return;
      } else {
        await widget.authApi.login(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      }

      widget.onAuthSuccess();
    } on ApiException catch (error) {
      setState(() {
        _errorMessage = error.message;
      });
    } on SocketException catch (_) {
      setState(() {
        _errorMessage = 'Không thể kết nối máy chủ. Vui lòng kiểm tra server và kết nối mạng.';
      });
    } on http.ClientException catch (_) {
      setState(() {
        _errorMessage = 'Không thể kết nối máy chủ. Vui lòng kiểm tra server và kết nối mạng.';
      });
    } on TimeoutException catch (_) {
      setState(() {
        _errorMessage = 'Máy chủ phản hồi quá lâu. Vui lòng thử lại.';
      });
    } catch (_) {
      setState(() {
        _errorMessage = 'Không thể xử lý yêu cầu. Vui lòng thử lại.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 140),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.ink, Color(0xFF232836), Color(0xFF5B161E)],
              stops: [0.0, 0.62, 1.0],
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x200F172A),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.primary, AppColors.primaryDark],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: _isRegisterMode
                    ? const Icon(
                        Icons.person_add_alt_1_rounded,
                        color: Colors.white,
                        size: 24,
                      )
                    : const Center(
                        child: BadmintonRacketIcon(
                          size: 24,
                          color: Colors.white,
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isRegisterMode
                          ? 'Tạo tài khoản mới'
                          : 'Chào mừng trở lại',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _isRegisterMode
                          ? 'Đăng ký để đặt sân và mua sắm thuận tiện hơn'
                          : 'Đăng nhập để tiếp tục sử dụng SanVaCau',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.78),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          height: 48,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderMuted),
          ),
          child: Row(
            children: [
              _AuthModeButton(
                label: 'Đăng nhập',
                selected: !_isRegisterMode,
                onTap: () => setState(() {
                  _isRegisterMode = false;
                  _errorMessage = null;
                }),
              ),
              _AuthModeButton(
                label: 'Đăng ký',
                selected: _isRegisterMode,
                onTap: () => setState(() {
                  _isRegisterMode = true;
                  _errorMessage = null;
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderMuted),
            boxShadow: AppColors.cardShadow,
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: AutofillGroup(
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    if (_isRegisterMode) ...[
                      TextFormField(
                        controller: _fullNameController,
                        decoration: const InputDecoration(
                          labelText: 'Họ tên',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.name],
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Nhập họ tên'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phoneController,
                        decoration: const InputDecoration(
                          labelText: 'Số điện thoại',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.telephoneNumber],
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: _emailController,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      validator: _validateEmail,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _passwordController,
                      decoration: InputDecoration(
                        labelText: 'Mật khẩu',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _showPassword
                              ? 'Ẩn mật khẩu'
                              : 'Hiện mật khẩu',
                          onPressed: () =>
                              setState(() => _showPassword = !_showPassword),
                          icon: Icon(
                            _showPassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                        ),
                      ),
                      obscureText: !_showPassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: [
                        _isRegisterMode
                            ? AutofillHints.newPassword
                            : AutofillHints.password,
                      ],
                      onFieldSubmitted: (_) => _submit(),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Nhập mật khẩu';
                        }

                        if (value.length < 6) {
                          return 'Mật khẩu tối thiểu 6 ký tự';
                        }

                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (!_isRegisterMode)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _isSubmitting
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            ForgotPasswordPage(authApi: widget.authApi),
                      ),
                    ),
              child: const Text('Quên mật khẩu?'),
            ),
          ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.error_outline,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _errorMessage!,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        AuthPrimaryButton(
          label: _isSubmitting
              ? 'Đang xử lý...'
              : (_isRegisterMode ? 'Tạo tài khoản' : 'Đăng nhập'),
          icon: _isRegisterMode
              ? Icons.person_add_alt_1_rounded
              : Icons.arrow_forward_rounded,
          loading: _isSubmitting,
          onPressed: _isSubmitting ? null : _submit,
        ),
      ],
    );
  }
}

class _AuthModeButton extends StatelessWidget {
  const _AuthModeButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x120F172A),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.textPrimary : AppColors.textSecondary,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
