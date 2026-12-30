import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// A lightweight liquid-glass surface for toolbars, cards and video overlays.
///
/// Long scrolling lists deliberately do not use this widget: a backdrop blur
/// for every row would create more GPU work than it saves in visual polish.
class LiquidGlassContainer extends StatelessWidget {
  const LiquidGlassContainer({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.borderRadius = AudenicPalette.radiusCard,
    this.blur = 18,
    this.enableBlur = true,
    this.tint,
    this.border,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double borderRadius;
  final double blur;
  final bool enableBlur;
  final Color? tint;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = BorderRadius.circular(borderRadius);
    final glassTint = tint ??
        (p.isDark
            ? Colors.white.withValues(alpha: 0.075)
            : Colors.white.withValues(alpha: 0.58));
    final glassBorder = border ??
        (p.isDark
            ? Colors.white.withValues(alpha: 0.16)
            : p.border.withValues(alpha: 0.82));

    return Container(
      margin: margin,
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            if (enableBlur && blur > 0)
              Positioned.fill(
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                  child: const SizedBox.expand(),
                ),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      glassTint,
                      glassTint.withValues(alpha: p.isDark ? 0.035 : 0.34),
                    ],
                  ),
                  border: Border.all(color: glassBorder, width: 1),
                  borderRadius: radius,
                ),
              ),
            ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}
