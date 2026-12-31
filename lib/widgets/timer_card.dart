import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/timer_models.dart';
import '../state/timer_controller.dart';
import '../theme/app_theme.dart';
import 'timer_ring_painter.dart';

/// The hero timer surface: a borderless focus stage on the app canvas with a
/// segmented phase switcher, a hairline progress ring, and primary/ghost
/// controls. All colours come from [AppPalette]; the active mode accent tints
/// the ring, the primary button, and the ambient glow behind the ring.
class TimerCard extends StatelessWidget {
  const TimerCard({
    super.key,
    required this.controller,
    this.onToggleMiniMode,
  });

  final TimerController controller;
  final VoidCallback? onToggleMiniMode;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final AppPalette palette = context.palette;
            final Color accent =
                palette.accentFor(controller.phase);
            final bool wideStage = constraints.maxWidth >= 420;
            final double ringSize = wideStage ? 280 : 220;

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _PhaseSwitcher(controller: controller, palette: palette),
                const SizedBox(height: 28),
                _buildHeroStage(
                  context,
                  palette: palette,
                  accent: accent,
                  ringSize: ringSize,
                  stageWidth: constraints.maxWidth,
                ),
                const SizedBox(height: 28),
                _buildControls(context, palette: palette, accent: accent),
                if (controller.runState == TimerRunState.running ||
                    controller.runState == TimerRunState.paused) ...<Widget>[
                  const SizedBox(height: 24),
                  _buildFooter(context, palette: palette),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildHeroStage(
    BuildContext context, {
    required AppPalette palette,
    required Color accent,
    required double ringSize,
    required double stageWidth,
  }) {
    // Ambient radial glow tinted by the active accent. Positioned so it
    // extends past the ring without affecting layout, and clamped to the
    // stage width so narrow layouts never overflow.
    final double glowSize = math.min(ringSize * 1.6, stageWidth);
    final double glowInset = (glowSize - ringSize) / 2;

    // Contract: 96px hero digits at >=900px windows, 72px below.
    final bool largeDigits = MediaQuery.sizeOf(context).width >= 900;
    final String? taskTitle = controller.activeTaskTitle;

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: <Widget>[
        Positioned(
          top: -glowInset,
          bottom: -glowInset,
          left: -glowInset,
          right: -glowInset,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: <Color>[
                  accent.withValues(alpha: 0.07),
                  accent.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ),
        SizedBox(
          key: controller.runState == TimerRunState.idle
              ? null
              : const ValueKey<String>('timer_card_progress'),
          width: ringSize,
          height: ringSize,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(
                  painter: TimerRingPainter(
                    progress: controller.progress,
                    activeColor: accent,
                    trackColor: palette.hairline,
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: (ringSize - 150) / 2,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      controller.phaseHeaderLabel.toUpperCase(),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        controller.formattedTime,
                        maxLines: 1,
                        softWrap: false,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: largeDigits ? 96 : 72,
                          fontWeight: largeDigits ? FontWeight.w300 : FontWeight.w400,
                          letterSpacing: largeDigits ? -2.5 : -1.5,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ),
                    if (taskTitle != null && taskTitle.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        taskTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildControls(
    BuildContext context, {
    required AppPalette palette,
    required Color accent,
  }) {
    final List<Widget> children;
    if (controller.phase != TimerPhase.pomodoro) {
      // Breaks never pause: they only start, skip, or stop.
      if (controller.runState == TimerRunState.idle) {
        children = <Widget>[
          _PrimaryButton(
            label: 'START',
            accent: accent,
            onPressed: controller.start,
          ),
          _GhostTextButton(label: 'SKIP', onPressed: controller.skipPhase),
        ];
      } else {
        children = <Widget>[
          _GhostTextButton(label: 'SKIP', onPressed: controller.skipPhase),
          _GhostTextButton(label: 'STOP', onPressed: controller.stop),
        ];
      }
    } else {
      switch (controller.runState) {
        case TimerRunState.idle:
          children = <Widget>[
            _PrimaryButton(
              label: 'START',
              accent: accent,
              onPressed: controller.start,
            ),
            _GhostTextButton(label: 'STOP', onPressed: null),
          ];
        case TimerRunState.running:
          children = <Widget>[
            _PrimaryButton(
              label: 'PAUSE',
              accent: accent,
              onPressed: controller.pause,
            ),
            _GhostTextButton(label: 'STOP', onPressed: controller.stop),
          ];
        case TimerRunState.paused:
          children = <Widget>[
            _PrimaryButton(
              label: 'RESUME',
              accent: accent,
              onPressed: controller.resume,
            ),
            _GhostTextButton(label: 'DONE', onPressed: controller.doneEarly),
          ];
      }
    }

    if (onToggleMiniMode != null) {
      children.add(
        IconButton(
          onPressed: onToggleMiniMode,
          tooltip: 'Mini Mode (M)',
          icon: Icon(
            Icons.picture_in_picture_alt_outlined,
            color: palette.textSecondary,
          ),
        ),
      );
    }

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 10,
      children: children,
    );
  }

  Widget _buildFooter(BuildContext context, {required AppPalette palette}) {
    final TimeOfDay next = TimeOfDay.fromDateTime(
      controller.estimatedNextLongBreak(DateTime.now()),
    );
    final String formatted = MaterialLocalizations.of(context).formatTimeOfDay(
      next,
      alwaysUse24HourFormat: MediaQuery.of(context).alwaysUse24HourFormat,
    );

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: BoxDecoration(
        border: Border.all(color: palette.hairline),
        borderRadius: BorderRadius.circular(AppTheme.controlRadius),
      ),
      child: Text(
        'NEXT LONG BREAK · $formatted',
        style: TextStyle(
          color: palette.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

/// Custom segmented pill switcher: hairline-bordered track with a raised
/// active thumb. No Material segmented-button chrome.
class _PhaseSwitcher extends StatelessWidget {
  const _PhaseSwitcher({required this.controller, required this.palette});

  final TimerController controller;
  final AppPalette palette;

  static const List<(String, TimerPhase)> _phases = <(String, TimerPhase)>[
    ('Pomodoro', TimerPhase.pomodoro),
    ('Short Break', TimerPhase.shortBreak),
    ('Long Break', TimerPhase.longBreak),
  ];

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: palette.hairline),
          borderRadius: BorderRadius.circular(999),
        ),
        padding: const EdgeInsets.all(3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final (String label, TimerPhase phase) in _phases)
              _SwitchSegment(
                label: label,
                selected: controller.phase == phase,
                palette: palette,
                onTap: () => controller.selectPhase(phase),
              ),
          ],
        ),
      ),
    );
  }
}

class _SwitchSegment extends StatelessWidget {
  const _SwitchSegment({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? palette.surfaceRaised : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? palette.textPrimary : palette.textSecondary,
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

/// Solid mode-accent primary action: minimum 132x40, uppercase label.
class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.accent,
    required this.onPressed,
  });

  final String label;
  final Color accent;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        disabledBackgroundColor: accent.withValues(alpha: 0.4),
        disabledForegroundColor: Colors.white70,
        minimumSize: const Size(132, 40),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.controlRadius),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
        ),
      ),
    );
  }
}

/// Ghost secondary action: borderless text with a raised hover fill.
class _GhostTextButton extends StatelessWidget {
  const _GhostTextButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: palette.textSecondary,
        disabledForegroundColor: palette.textMuted,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.controlRadius),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
        ),
      ),
    );
  }
}