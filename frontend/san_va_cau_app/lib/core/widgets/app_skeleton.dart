import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class AppSkeletonShimmer extends StatefulWidget {
  const AppSkeletonShimmer({super.key, required this.child});

  final Widget child;

  @override
  State<AppSkeletonShimmer> createState() => _AppSkeletonShimmerState();
}

class _AppSkeletonShimmerState extends State<AppSkeletonShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SkeletonAnimationScope(
      animation: _controller,
      child: Semantics(
        label: 'Đang tải dữ liệu',
        child: ExcludeSemantics(child: widget.child),
      ),
    );
  }
}

class _SkeletonAnimationScope extends InheritedWidget {
  const _SkeletonAnimationScope({
    required this.animation,
    required super.child,
  });

  final Animation<double> animation;

  static Animation<double>? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_SkeletonAnimationScope>()
        ?.animation;
  }

  @override
  bool updateShouldNotify(_SkeletonAnimationScope oldWidget) =>
      animation != oldWidget.animation;
}

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = 10,
    this.shape = BoxShape.rectangle,
  });

  final double? width;
  final double height;
  final double borderRadius;
  final BoxShape shape;

  @override
  Widget build(BuildContext context) {
    final animation = _SkeletonAnimationScope.maybeOf(context);
    if (animation == null) {
      return AppSkeletonShimmer(child: _buildBox(null));
    }
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => _buildBox(animation.value),
    );
  }

  Widget _buildBox(double? progress) {
    final t = progress ?? 0.35;
    final begin = Alignment(-1.4 + t * 2.8, -0.2);
    final end = Alignment(-0.2 + t * 2.8, 0.2);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        shape: shape,
        borderRadius: shape == BoxShape.circle
            ? null
            : BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: begin,
          end: end,
          colors: const [
            Color(0xFFEAEEF5),
            Color(0xFFF8FAFC),
            Color(0xFFEAEEF5),
          ],
        ),
      ),
    );
  }
}

class HomeDataSkeleton extends StatelessWidget {
  const HomeDataSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppSkeletonShimmer(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SkeletonBox(width: 150, height: 20, borderRadius: 8),
                SkeletonBox(width: 68, height: 16, borderRadius: 8),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 224,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 3,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, _) => Container(
                  width: 156,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.borderMuted),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(height: 112, borderRadius: 12),
                      SizedBox(height: 10),
                      SkeletonBox(width: 68, height: 12, borderRadius: 6),
                      SizedBox(height: 8),
                      SkeletonBox(height: 14, borderRadius: 6),
                      SizedBox(height: 6),
                      SkeletonBox(width: 96, height: 16, borderRadius: 6),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const SkeletonBox(width: 136, height: 20, borderRadius: 8),
            const SizedBox(height: 12),
            for (var i = 0; i < 2; i++) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.borderMuted),
                ),
                child: const Row(
                  children: [
                    SkeletonBox(width: 84, height: 76, borderRadius: 12),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonBox(width: 88, height: 12, borderRadius: 6),
                          SizedBox(height: 8),
                          SkeletonBox(height: 16, borderRadius: 6),
                          SizedBox(height: 6),
                          SkeletonBox(width: 140, height: 12, borderRadius: 6),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (i == 0) const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

class ProductGridSkeleton extends StatelessWidget {
  const ProductGridSkeleton({super.key, this.itemCount = 6});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return AppSkeletonShimmer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 600 ? 3 : 2;
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 108),
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              mainAxisExtent: 256,
            ),
            itemCount: itemCount,
            itemBuilder: (_, _) => Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.borderMuted),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(height: 130, borderRadius: 14),
                  SizedBox(height: 10),
                  SkeletonBox(width: 72, height: 12, borderRadius: 6),
                  SizedBox(height: 8),
                  SkeletonBox(height: 15, borderRadius: 6),
                  SizedBox(height: 6),
                  SkeletonBox(width: 104, height: 15, borderRadius: 6),
                  Spacer(),
                  SkeletonBox(width: 92, height: 18, borderRadius: 8),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class ProductDetailSkeleton extends StatelessWidget {
  const ProductDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppSkeletonShimmer(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          const SkeletonBox(height: 260, borderRadius: 22),
          const SizedBox(height: 16),
          const Row(
            children: [
              SkeletonBox(width: 76, height: 24, borderRadius: 999),
              SizedBox(width: 8),
              SkeletonBox(width: 96, height: 24, borderRadius: 999),
            ],
          ),
          const SizedBox(height: 12),
          const SkeletonBox(height: 24, borderRadius: 8),
          const SizedBox(height: 8),
          const SkeletonBox(width: 210, height: 22, borderRadius: 8),
          const SizedBox(height: 14),
          const SkeletonBox(width: 148, height: 28, borderRadius: 10),
          const SizedBox(height: 20),
          const SkeletonBox(width: 112, height: 16, borderRadius: 6),
          const SizedBox(height: 10),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SkeletonBox(width: 74, height: 36, borderRadius: 10),
              SkeletonBox(width: 74, height: 36, borderRadius: 10),
              SkeletonBox(width: 74, height: 36, borderRadius: 10),
            ],
          ),
          const SizedBox(height: 24),
          const SkeletonBox(height: 14, borderRadius: 6),
          const SizedBox(height: 8),
          const SkeletonBox(height: 14, borderRadius: 6),
          const SizedBox(height: 8),
          const SkeletonBox(width: 220, height: 14, borderRadius: 6),
        ],
      ),
    );
  }
}

class CartListSkeleton extends StatelessWidget {
  const CartListSkeleton({super.key, this.itemCount = 3});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return AppSkeletonShimmer(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, _) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderMuted),
          ),
          child: const Row(
            children: [
              SkeletonBox(width: 22, height: 22, shape: BoxShape.circle),
              SizedBox(width: 12),
              SkeletonBox(width: 84, height: 88, borderRadius: 12),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(height: 16, borderRadius: 6),
                    SizedBox(height: 6),
                    SkeletonBox(width: 90, height: 13, borderRadius: 6),
                    SizedBox(height: 8),
                    SkeletonBox(width: 112, height: 16, borderRadius: 6),
                    SizedBox(height: 12),
                    SkeletonBox(width: 100, height: 34, borderRadius: 10),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BookingBranchesSkeleton extends StatelessWidget {
  const BookingBranchesSkeleton({super.key, this.itemCount = 3});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return AppSkeletonShimmer(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, _) => Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderMuted),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(height: 112, borderRadius: 0),
              Padding(
                padding: EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 180, height: 18, borderRadius: 8),
                    SizedBox(height: 8),
                    SkeletonBox(height: 14, borderRadius: 6),
                    SizedBox(height: 10),
                    SkeletonBox(width: 128, height: 22, borderRadius: 999),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BookingTimelineSkeleton extends StatelessWidget {
  const BookingTimelineSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppSkeletonShimmer(
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 5,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, _) => Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderMuted),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(width: 120, height: 16, borderRadius: 6),
              SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: SkeletonBox(height: 36, borderRadius: 8)),
                  SizedBox(width: 8),
                  Expanded(child: SkeletonBox(height: 36, borderRadius: 8)),
                  SizedBox(width: 8),
                  Expanded(child: SkeletonBox(height: 36, borderRadius: 8)),
                  SizedBox(width: 8),
                  Expanded(child: SkeletonBox(height: 36, borderRadius: 8)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ListCardsSkeleton extends StatelessWidget {
  const ListCardsSkeleton({
    super.key,
    this.itemCount = 5,
    this.hasLeadingThumb = true,
  });

  final int itemCount;
  final bool hasLeadingThumb;

  @override
  Widget build(BuildContext context) {
    return AppSkeletonShimmer(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, _) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderMuted),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasLeadingThumb) ...[
                const SkeletonBox(width: 64, height: 64, borderRadius: 12),
                const SizedBox(width: 12),
              ],
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 110, height: 12, borderRadius: 6),
                    SizedBox(height: 8),
                    SkeletonBox(height: 16, borderRadius: 6),
                    SizedBox(height: 6),
                    SkeletonBox(width: 168, height: 14, borderRadius: 6),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DetailPageSkeleton extends StatelessWidget {
  const DetailPageSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppSkeletonShimmer(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: const [
          SkeletonBox(height: 200, borderRadius: 18),
          SizedBox(height: 16),
          SkeletonBox(width: 112, height: 14, borderRadius: 6),
          SizedBox(height: 10),
          SkeletonBox(height: 22, borderRadius: 8),
          SizedBox(height: 8),
          SkeletonBox(width: 220, height: 22, borderRadius: 8),
          SizedBox(height: 20),
          SkeletonBox(height: 14, borderRadius: 6),
          SizedBox(height: 8),
          SkeletonBox(height: 14, borderRadius: 6),
          SizedBox(height: 8),
          SkeletonBox(width: 240, height: 14, borderRadius: 6),
          SizedBox(height: 16),
          SkeletonBox(height: 14, borderRadius: 6),
          SizedBox(height: 8),
          SkeletonBox(width: 180, height: 14, borderRadius: 6),
        ],
      ),
    );
  }
}
