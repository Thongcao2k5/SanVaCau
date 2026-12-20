import 'package:flutter/material.dart';

class BadmintonRacketIcon extends StatelessWidget {
  const BadmintonRacketIcon({
    super.key,
    this.size = 24,
    this.color,
    this.duotone = false,
  });

  final double size;
  final Color? color;
  final bool duotone;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = duotone
        ? null
        : (color ?? IconTheme.of(context).color);
    return Image.asset(
      duotone
          ? 'assets/demo/badminton-racket-badge.png'
          : 'assets/demo/badminton-booking-icon.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      color: effectiveColor,
      colorBlendMode: effectiveColor != null ? BlendMode.srcIn : null,
      excludeFromSemantics: true,
    );
  }
}
