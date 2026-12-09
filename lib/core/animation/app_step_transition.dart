import 'package:flutter/material.dart';

import 'app_motion.dart';

/// Animates only the active step, avoiding duplicate forms.
class AppStepTransition extends StatefulWidget {
  const AppStepTransition({super.key, required this.step, required this.child});

  final int step;
  final Widget child;

  @override
  State<AppStepTransition> createState() => _AppStepTransitionState();
}

class _AppStepTransitionState extends State<AppStepTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  double _direction = 1;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: AppMotion.step,
      value: 1,
    );
  }

  @override
  void didUpdateWidget(covariant AppStepTransition oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.step == widget.step) return;

    _direction = widget.step > oldWidget.step ? 1 : -1;

    if (AppMotion.reduced(context)) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (AppMotion.reduced(context)) {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _controller.drive(CurveTween(curve: AppMotion.curve));

    return FadeTransition(
      opacity: progress.drive(Tween<double>(begin: 0.65, end: 1)),
      child: SlideTransition(
        position: progress.drive(
          Tween<Offset>(begin: Offset(0.035 * _direction, 0), end: Offset.zero),
        ),
        textDirection: Directionality.of(context),
        child: widget.child,
      ),
    );
  }
}
