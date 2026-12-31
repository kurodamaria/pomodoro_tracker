import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/timer_models.dart';
import '../state/timer_controller.dart';
import '../theme/app_theme.dart';
import 'pressable_scale.dart';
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
                // P2: cross-fade the accent palette (ring, glow, primary CTA)
                // when the phase changes instead of snapping between colours.
                _AccentCrossFade(
                  target: accent,
                  builder:
                      (
                        BuildContext innerContext,
                        Color animatedAccent,
                      ) {
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            _buildHeroStage(
                              innerContext,
                              palette: palette,
                              accent: animatedAccent,
                              ringSize: ringSize,
                              stageWidth: constraints.maxWidth,
                            ),
                            const SizedBox(height: 28),
                            _buildControls(
                              innerContext,
                              palette: palette,
                              accent: animatedAccent,
                            ),
                            if (controller.runState ==
                                    TimerRunState.running ||
                                controller.runState == TimerRunState.paused) ...<Widget>[
                              const SizedBox(height: 24),
                              _buildFooter(innerContext, palette: palette),
                            ],
                          ],
                        );
                      },
                ),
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
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: controller.progress),
                  // Snap instantly back to zero on stop/skip/phase switch so
                  // the arc never visibly rewinds; ease every forward tick.
                  duration: controller.progress == 0.0
                      ? Duration.zero
                      : AppTheme.kStandardMotion,
                  curve: Curves.easeOutCubic,
                  builder:
                      (
                        BuildContext ringContext,
                        double value,
                        Widget? _,
                      ) {
                        return CustomPaint(
                          painter: TimerRingPainter(
                            progress: value,
                            activeColor: accent,
                            trackColor: palette.hairline,
                          ),
                        );
                      },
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
                    _RollingTimerDigits(
                      formattedTime: controller.formattedTime,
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
            tooltip: 'Start (Space)',
            onPressed: controller.start,
          ),
          _GhostTextButton(
            label: 'SKIP',
            tooltip: 'Skip (S)',
            onPressed: controller.skipPhase,
          ),
        ];
      } else {
        children = <Widget>[
          _GhostTextButton(
            label: 'SKIP',
            tooltip: 'Skip (S)',
            onPressed: controller.skipPhase,
          ),
          _GhostTextButton(
            label: 'STOP',
            tooltip: 'Stop (Esc)',
            onPressed: controller.stop,
          ),
        ];
      }
    } else {
      switch (controller.runState) {
        case TimerRunState.idle:
          children = <Widget>[
            _PrimaryButton(
              label: 'START',
              accent: accent,
              tooltip: 'Start (Space)',
              onPressed: controller.start,
            ),
            _GhostTextButton(
              label: 'STOP',
              tooltip: 'Stop (Esc)',
              onPressed: null,
            ),
          ];
        case TimerRunState.running:
          children = <Widget>[
            _PrimaryButton(
              label: 'PAUSE',
              accent: accent,
              tooltip: 'Pause (Space)',
              onPressed: controller.pause,
            ),
            _GhostTextButton(
              label: 'STOP',
              tooltip: 'Stop (Esc)',
              onPressed: controller.stop,
            ),
          ];
        case TimerRunState.paused:
          children = <Widget>[
            _PrimaryButton(
              label: 'RESUME',
              accent: accent,
              tooltip: 'Resume (Space)',
              onPressed: controller.resume,
            ),
            _GhostTextButton(
              label: 'DONE',
              tooltip: 'Finish early',
              onPressed: controller.doneEarly,
            ),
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
      // P2: tactile press/hover feedback on the primary CTA and every
      // secondary control (STOP, SKIP, DONE, Mini Mode).
      children: children
          .map((Widget child) => PressableScale(child: child))
          .toList(),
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

/// Custom segmented pill switcher: hairline-bordered track with a sliding
/// raised thumb (P2). The thumb glides to the selected segment over
/// [AppTheme.kStandardMotion]; the label style cross-fades. No Material
/// segmented-button chrome.
class _PhaseSwitcher extends StatelessWidget {
  const _PhaseSwitcher({required this.controller, required this.palette});

  final TimerController controller;
  final AppPalette palette;

  static const List<(String, TimerPhase, String)> _phases =
      <(String, TimerPhase, String)>[
        ('Pomodoro', TimerPhase.pomodoro, '1'),
        ('Short Break', TimerPhase.shortBreak, '2'),
        ('Long Break', TimerPhase.longBreak, '3'),
      ];

  /// Equal segment width so the sliding thumb always lands under its label.
  static const double _segmentWidth = 104;

  @override
  Widget build(BuildContext context) {
    final int selectedIndex = _phases.indexWhere(
      ((String, TimerPhase, String) entry) => entry.$2 == controller.phase,
    );
    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: palette.hairline),
          borderRadius: BorderRadius.circular(999),
        ),
        padding: const EdgeInsets.all(3),
        child: Stack(
          children: <Widget>[
            // Sliding thumb behind the labels.
            Positioned.fill(
              child: AnimatedAlign(
                alignment: Alignment((selectedIndex - 1).toDouble(), 0),
                duration: reduceMotion
                    ? Duration.zero
                    : AppTheme.kStandardMotion,
                curve: AppTheme.kMotionCurve,
                child: FractionallySizedBox(
                  widthFactor: 1 / 3,
                  heightFactor: 1.0,
                  child: Container(
                    decoration: BoxDecoration(
                      color: palette.surfaceRaised,
                      border: Border.all(color: palette.hairline),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (
                  final (String label, TimerPhase phase, String hotkey)
                  in _phases
                )
                  Tooltip(
                    message: '$label ($hotkey)',
                    child: _SwitchSegment(
                      label: label,
                      selected: controller.phase == phase,
                      palette: palette,
                      onTap: () => controller.selectPhase(phase),
                    ),
                  ),
              ],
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
      child: SizedBox(
        width: _PhaseSwitcher._segmentWidth,
        child: AnimatedDefaultTextStyle(
          duration: AppTheme.kFastMotion,
          curve: Curves.easeOut,
          style: TextStyle(
            color: selected ? palette.textPrimary : palette.textSecondary,
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
          child: Text(label, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

/// Cross-fades the mode accent over [AppTheme.kAccentMotion] whenever the
/// target colour changes (phase switch) so the ring, ambient glow, and
/// primary CTA glide between palettes instead of snapping. Snaps instantly
/// under reduced motion.
class _AccentCrossFade extends StatelessWidget {
  const _AccentCrossFade({required this.target, required this.builder});

  final Color target;
  final Widget Function(BuildContext context, Color color) builder;

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: target),
      duration: reduceMotion ? Duration.zero : AppTheme.kAccentMotion,
      builder: (BuildContext context, Color? value, Widget? _) {
        return builder(context, value ?? target);
      },
    );
  }
}

/// Per-digit rolling timer display (P2): each character lives in its own
/// fixed-width slot and only the slot whose character actually changed
/// animates (180 ms fade + subtle vertical slide), so static digits never
/// jitter horizontally.
///
/// Exposes the full formatted time as a semantics label (child digit nodes
/// are replaced by that single label via `excludeSemantics`), and keeps a
/// hidden concatenated [Text] anchor so `find.text('25 : 00')`-style checks
/// keep working.
class _RollingTimerDigits extends StatelessWidget {
  const _RollingTimerDigits({
    required this.formattedTime,
    required this.style,
  });

  final String formattedTime;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      label: formattedTime,
      // Replace all child semantics (per-digit nodes + hidden anchor) with
      // this single labelled node.
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final String ch in formattedTime.split(''))
                  _DigitSlot(
                    char: ch,
                    reduceMotion: reduceMotion,
                    style: style,
                  ),
              ],
            ),
            // Hidden anchor keeping find.text compatible with the old
            // single concatenated Text node.
            Opacity(
              opacity: 0,
              child: IgnorePointer(
                child: Text(
                  formattedTime,
                  maxLines: 1,
                  softWrap: false,
                  style: style,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DigitSlot extends StatelessWidget {
  const _DigitSlot({
    required this.char,
    required this.reduceMotion,
    required this.style,
  });

  final String char;
  final bool reduceMotion;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final double fontSize = style.fontSize ?? 16;
    final double slotWidth = switch (char) {
      ' ' => 0.34 * fontSize,
      ':' => 0.42 * fontSize,
      _ => 0.62 * fontSize,
    };
    return SizedBox(
      width: slotWidth,
      child: AnimatedSwitcher(
        duration: reduceMotion ? Duration.zero : AppTheme.kDigitMotion,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeOutCubic,
        transitionBuilder: (Widget child, Animation<double> animation) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, -0.06),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        // Same character => same key => no animation; only the digit that
        // actually changed rolls.
        child: Text(char, key: ValueKey<String>(char), style: style),
      ),
    );
  }
}

/// Solid mode-accent primary action: minimum 132x40, uppercase label.
class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.accent,
    this.tooltip,
    required this.onPressed,
  });

  final String label;
  final Color accent;
  final String? tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final Widget button = ElevatedButton(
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
    if (tooltip == null) {
      return button;
    }
    return Tooltip(message: tooltip!, child: button);
  }
}

/// Ghost secondary action: borderless text with a raised hover fill.
class _GhostTextButton extends StatelessWidget {
  const _GhostTextButton({
    required this.label,
    this.tooltip,
    required this.onPressed,
  });

  final String label;
  final String? tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Widget button = TextButton(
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
    if (tooltip == null) {
      return button;
    }
    return Tooltip(message: tooltip!, child: button);
  }
}