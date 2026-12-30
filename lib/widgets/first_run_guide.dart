import 'package:flutter/material.dart';

/// One page of the first-run onboarding flow.
class GuideStep {
  const GuideStep({required this.title, required this.body});

  final String title;
  final String body;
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
      title: 'Welcome to Pomodoro Tracker',
      body:
          'Everything stays on this device — no account, no cloud. '
          'A Pomodoro is a focused work sprint (25 minutes by default) '
          'followed by a short break; every fourth Pomodoro earns a '
          'longer break.',
    ),
    GuideStep(
      title: 'Run your focus',
      body:
          'Press Space to start or pause, and S to skip a phase. '
          'Pick a category chip on any task to label your sessions, and '
          'switch on brown noise under Settings > Notifications to '
          'drown out distractions.',
    ),
    GuideStep(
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
    return AlertDialog(
      key: const ValueKey<String>('first_run_guide'),
      title: Text(step.title),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Step ${_step + 1} of ${_steps.length}',
              style: Theme.of(context).textTheme.labelSmall,
            ),
            const SizedBox(height: 8),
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
