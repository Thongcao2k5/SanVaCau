import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';

class HomeQuickActions extends StatelessWidget {
  const HomeQuickActions({
    required this.onBookCourtPressed,
    required this.onViewProductsPressed,
    required this.onViewNewsPressed,
    required this.onViewBranchesPressed,
    super.key,
  });

  final VoidCallback onBookCourtPressed;
  final VoidCallback onViewProductsPressed;
  final VoidCallback onViewNewsPressed;
  final VoidCallback onViewBranchesPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                width: 4,
                height: 20,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tiện ích',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                'Truy cập nhanh',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _BentoActionCard(
                  icon: Symbols.event_available_rounded,
                  title: 'Đặt sân',
                  subtitle: 'Chọn khung 30 phút',
                  accentColor: AppColors.primary,
                  highlighted: true,
                  onTap: onBookCourtPressed,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _BentoActionCard(
                  icon: Symbols.shopping_bag_rounded,
                  title: 'Mua sắm',
                  subtitle: 'Vợt, giày & phụ kiện',
                  accentColor: const Color(0xFFF97316),
                  onTap: onViewProductsPressed,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _BentoActionCard(
                  icon: Symbols.location_on_rounded,
                  title: 'Chi nhánh',
                  subtitle: 'Cơ sở gần bạn',
                  accentColor: const Color(0xFF0891B2),
                  onTap: onViewBranchesPressed,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _BentoActionCard(
                  icon: Symbols.newspaper_rounded,
                  title: 'Tin tức',
                  subtitle: 'Giải đấu & mẹo hay',
                  accentColor: const Color(0xFF4F46E5),
                  onTap: onViewNewsPressed,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BentoActionCard extends StatefulWidget {
  const _BentoActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accentColor;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  State<_BentoActionCard> createState() => _BentoActionCardState();
}

class _BentoActionCardState extends State<_BentoActionCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = widget.highlighted;
    final borderColor = isDark
        ? AppColors.primary.withValues(alpha: 0.45)
        : widget.accentColor.withValues(alpha: 0.18);

    return Semantics(
      button: true,
      label: widget.title,
      child: AnimatedScale(
        scale: _isPressed ? 0.97 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: Container(
          decoration: BoxDecoration(
            gradient: isDark
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.ink, Color(0xFF7F1D1D)],
                  )
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      widget.accentColor.withValues(alpha: 0.08),
                      AppColors.surface,
                    ],
                  ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
            boxShadow: isDark
                ? [
                    BoxShadow(
                      color: AppColors.primaryDark.withValues(alpha: 0.22),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : AppColors.cardShadow,
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (value) {
                if (_isPressed == value) return;
                setState(() => _isPressed = value);
              },
              child: Stack(
                children: [
                  Positioned(
                    right: -10,
                    bottom: -12,
                    child: Transform.rotate(
                      angle: -0.22,
                      child: Icon(
                        widget.icon,
                        size: 56,
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : widget.accentColor.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.primary
                                    : widget.accentColor.withValues(
                                        alpha: 0.14,
                                      ),
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        (isDark
                                                ? AppColors.primary
                                                : widget.accentColor)
                                            .withValues(alpha: 0.22),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Icon(
                                widget.icon,
                                color: isDark
                                    ? Colors.white
                                    : widget.accentColor,
                                size: 20,
                                fill: 0,
                                weight: 500,
                                opticalSize: 24,
                              ),
                            ),
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.12)
                                    : widget.accentColor.withValues(
                                        alpha: 0.09,
                                      ),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.arrow_outward_rounded,
                                size: 13,
                                color: isDark
                                    ? Colors.white
                                    : widget.accentColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? Colors.white
                                    : AppColors.textPrimary,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.78)
                                    : AppColors.textSecondary,
                                fontSize: 11.5,
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
