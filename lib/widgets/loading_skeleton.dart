import 'package:flutter/material.dart';

import '../core/theme/app_tokens.dart';

/// Static, theme-aware shapes for initial loads. Screen readers get one status.
class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    liveRegion: true,
    child: ExcludeSemantics(child: child),
  );
}

class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({super.key, required this.height, this.width});

  final double height;
  final double? width;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: width,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(AppRadius.control),
    ),
  );
}

class SkeletonRows extends StatelessWidget {
  const SkeletonRows({
    super.key,
    this.count = 4,
    this.leadingSize = 40,
    this.rowHeight = 64,
  });

  final int count;
  final double leadingSize;
  final double rowHeight;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var index = 0; index < count; index++)
        SizedBox(
          height: rowHeight,
          child: Row(
            children: [
              SkeletonBlock(width: leadingSize, height: leadingSize),
              const SizedBox(width: AppSpacing.md),
              const Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBlock(width: 144, height: 14),
                    SizedBox(height: AppSpacing.sm),
                    SkeletonBlock(width: 100, height: 10),
                  ],
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class LoadingRowsView extends StatelessWidget {
  const LoadingRowsView({
    super.key,
    required this.label,
    this.maxWidth = 680,
    this.header,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
  });

  final String label;
  final double maxWidth;
  final Widget? header;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: LoadingSkeleton(
        label: label,
        child: ListView(
          padding: padding,
          children: [?header, const SkeletonRows()],
        ),
      ),
    ),
  );
}
