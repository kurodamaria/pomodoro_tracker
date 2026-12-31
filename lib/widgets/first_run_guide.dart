import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// One page of the first-run onboarding flow.
class GuideStep {
  const GuideStep({required this.title, required this.body, this.icon});

  final String title;
  final String body;

  /// Optional glyph shown in the dialog's accent-tinted chip.
  final IconData? icon;
}

/// Three-step onboarding dialog shown once on a fresh install.
///
/// The flow is intentionally short and skippable: [onFinished] fires when the
/// user either walks through the last step or taps Skip, and the caller
/// persists the "seen" flag so the guide never interrupts again. Re-opening
/// it later is available from Settings > Application.
class FirstRunGuideDialog extends StatefulWidget {
  const FirstRunGuideDialog({
    super.key,
    required this.onFinished,
    this.steps = const <GuideStep>[],
  });

  /// Invoked when the guide is completed or skipped.
  final VoidCallback onFinished;

  /// The pages shown, in order. Empty means use the built-in defaults.
  final List<GuideStep> steps;


  @override
  State<FirstRunGuideDialog> createState() => _FirstRunGuideDialogState();
}

class _FirstRunGuideDialogState extends State<FirstRunGuideDialog> {
  static const List<GuideStep> _defaultSteps = <GuideStep>[
    GuideStep(
      icon: Icons.timer_rounded,
      title: 'Welcome to Pomodoro Tracker',
      body:
          'Everything stays on this device — no account, no cloud. '
          'A Pomodoro is a focused work sprint (25 minutes by default) '
          'followed by a short break; every fourth Pomodoro earns a '
          'longer break.',
    ),
    GuideStep(
      icon: Icons.bolt_rounded,
      title: 'Run your focus',
      body:
          'Press Space to start or pause, and S to skip a phase. '
          'Pick a category chip on any task to label your sessions, and '
          'switch on brown noise under Settings > Notifications to '
          'drown out distractions.',
    ),
    GuideStep(
      icon: Icons.push_pin_rounded,
      title: 'Stay in control',
      body:
          'Press M for Mini Mode and keep working from the corner of '
          'your screen. Desktop notifications announce phase changes, '
          'Stats tracks your streak and daily average, and you can '
          'reopen this guide from Settings > Application.',
    ),
  ];

  int _step = 0;

  List<GuideStep> get _steps =>
      widget.steps.isEmpty ? _defaultSteps : widget.steps;

  void _advance() {
    if (_step == _steps.length - 1) {
      widget.onFinished();
      return;
    }
    setState(() => _step += 1);
  }

  @override
  Widget build(BuildContext context) {
    final GuideStep step = _steps[_step];
    final bool isLast = _step == _steps.length - 1;
    final AppPalette palette = context.palette;
    return AlertDialog(
      key: const ValueKey<String>('first_run_guide'),
      title: Text(step.title),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Semantics(
              label: 'Step ${_step + 1} of ${_steps.length}',
              child: Row(
                key: const ValueKey<String>('first_run_progress'),
                children: <Widget>[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: palette.focusAccent.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    step.icon ?? Icons.timer_rounded,
                    size: 18,
                    color: palette.focusAccent,
                  ),
                ),
                const SizedBox(width: 12),
                for (int i = 0; i < _steps.length; i++) ...<Widget>[
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == _step ? palette.focusAccent : palette.hairline,
                      shape: BoxShape.circle,
                    ),
                  ),
                  if (i != _steps.length - 1) const SizedBox(width: 6),
                ],
              ],
            ),
            ),
            const SizedBox(height: 12),
            Text(step.body),
          ],
        ),
      ),
      actions: <Widget>[
        if (!isLast)
          TextButton(
            key: const ValueKey<String>('first_run_skip'),
            onPressed: widget.onFinished,
            child: const Text('Skip'),
          ),
        TextButton(
          key: const ValueKey<String>('first_run_next'),
          onPressed: _advance,
          child: Text(isLast ? 'Get started' : 'Next'),
        ),
      ],
    );
  }
}
