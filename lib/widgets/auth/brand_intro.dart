import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

class VeloraBrandSymbol extends StatelessWidget {
  const VeloraBrandSymbol({
    super.key,
    required this.size,
    this.color,
    this.useSplashPalette = false,
  });

  final double size;
  final Color? color;
  final bool useSplashPalette;

  @override
  Widget build(BuildContext context) {
    final variant = Theme.of(context).brightness.name;
    final image = Image.asset(
      'assets/images/brand/symbol-$variant.png',
      width: size,
      height: size,
      color: useSplashPalette ? null : color,
      colorBlendMode: BlendMode.srcIn,
      excludeFromSemantics: true,
    );

    return image;
  }
}

class VeloraWordmark extends StatelessWidget {
  const VeloraWordmark({super.key, required this.height, this.color});

  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final variant = Theme.of(context).brightness.name;
    return Image.asset(
      'assets/images/brand/wordmark-$variant.png',
      height: height,
      color: color,
      colorBlendMode: BlendMode.srcIn,
      fit: BoxFit.contain,
      semanticLabel: 'VELORA',
    );
  }
}

class BrandIntro extends StatelessWidget {
  const BrandIntro({super.key, required this.maxWidth, required this.child});

  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: math.max(
                  0,
                  constraints.maxHeight - AppSpacing.minTouchTarget,
                ),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: SizedBox(width: double.infinity, child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
