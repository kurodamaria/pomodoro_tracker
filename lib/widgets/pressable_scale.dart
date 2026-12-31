import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Tactile press/hover scale wrapper for desktop controls (P2 motion).
///
/// Wraps an existing button (or any widget) so it scales on pointer-down and
/// on hover without swallowing the child's tooltip, focus, or semantics: the
/// gesture layer is a translucent detector, so taps still reach the child
/// button underneath, and the [MouseRegion] only tracks hover state.
///
/// When [enabled] is false or the platform requests reduced motion
/// (`MediaQuery.disableAnimations`), the wrapper stays at scale 1.0.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onPressed,
    this.pressedScale = 0.96,
    this.enabled = true,
  });

  final Widget child;

  /// Optional standalone tap action. When wrapping a button that already owns
  /// its callback, leave this null so the action fires exactly once.
  final VoidCallback? onPressed;

  /// Scale applied while the pointer is pressed down.
  final double pressedScale;

  final bool enabled;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;
  bool _hovered = false;

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  double get _scale {
    if (!widget.enabled || _reduceMotion) {
      return 1.0;
    }
    // Contract: pressedScale while pressed, 1.0 otherwise. Hover state is
    // tracked for a subtle lift so desktop controls feel tactile.
    if (_pressed) {
      return widget.pressedScale;
    }
    return _hovered ? 1.01 : 1.0;
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() {
          _pressed = false;
          widget.onPressed?.call();
        }),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _scale,
          duration: AppTheme.kFastMotion,
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}
