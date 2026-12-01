import 'dart:ui';
import 'package:flutter/material.dart';

/// A container that applies a blur effect (glassmorphism) to its background.
class GlassContainer extends StatelessWidget {
  final Widget child;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final double blurAmount;
  final Color backgroundColor;
  final double borderRadius;

  /// Kenarlık rengi. `null` olduğunda mevcut varsayılan beyaz kenarlık
  /// kullanılır.
  final Color? borderColor;

  /// Kenarlığın dışına düşen yumuşak gölge rengi. `null` olduğunda gölge
  /// çizilmez.
  final Color? shadowColor;

  const GlassContainer({
    super.key,
    required this.child,
    this.height,
    this.padding,
    this.blurAmount = 15.0,
    this.backgroundColor = const Color(0xA61E1E1E), // 0xA6 is ~65% opacity
    this.borderRadius = 24.0,
    this.borderColor,
    this.shadowColor,
  });

  @override
  Widget build(BuildContext context) {
    final content = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurAmount, sigmaY: blurAmount),
        child: Container(
          height: height,
          padding: padding,
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: borderColor ?? Colors.white.withOpacity(0.08),
              width: 1,
            ),
          ),
          child: child,
        ),
      ),
    );

    if (shadowColor == null) return content;

    // Gölge ClipRRect tarafından kırpılmasın diye dışarıda çizilir.
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(color: shadowColor!, blurRadius: 14, spreadRadius: 1),
        ],
      ),
      child: content,
    );
  }
}
