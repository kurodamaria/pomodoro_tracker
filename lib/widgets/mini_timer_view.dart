import 'package:flutter/material.dart';

import '../models/task_models.dart';
import '../models/timer_models.dart';
import '../state/task_controller.dart';
import '../state/timer_controller.dart';
import '../theme/app_theme.dart';
import 'pressable_scale.dart';

/// The compact, full-bleed dock-mode surface.
class MiniTimerView extends StatelessWidget {
  const MiniTimerView({
    super.key,
    required this.controller,
    required this.isPinned,
    required this.onTogglePin,
    required this.onExpand,
    this.showCelebration = false,
    this.onDismissCelebration,
    this.taskController,
  });

  final TimerController controller;

  /// Optional task source for the active-task progress line. Kept optional
  /// so standalone [MiniTimerView] usages remain backwards-compatible.
  final TaskController? taskController;
  final bool isPinned;
  final VoidCallback onTogglePin;
  final VoidCallback onExpand;
  final bool showCelebration;
  final VoidCallback? onDismissCelebration;

  String _phaseLabel(TimerPhase phase) {
    switch (phase) {
      case TimerPhase.pomodoro:
        return 'POMODORO';
      case TimerPhase.shortBreak:
        return 'SHORT BREAK';
      case TimerPhase.longBreak:
        return 'LONG BREAK';
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[controller, ?taskController]),
      builder: (BuildContext context, Widget? _) {
        final AppPalette palette = context.palette;
        final TimerPhase phase = controller.phase;
        final String? taskTitle = controller.activeTaskTitle;
        final PomodoroTask? activeTask = taskController?.activeTask;
        final int remaining = activeTask == null
            ? 0
            : (activeTask.estimatedPomodoros - activeTask.completedPomodoros)
                  .clamp(0, 999);
        String? formattedFinish;
        if (activeTask != null) {
          final DateTime? finishTime = taskController!
              .estimatedFinishTimesToday(
                pomodoroMinutes: controller.settings.pomodoroMinutes,
              )[activeTask.id];
          if (finishTime != null) {
            formattedFinish = MaterialLocalizations.of(context).formatTimeOfDay(
              TimeOfDay.fromDateTime(finishTime),
              alwaysUse24HourFormat: MediaQuery.of(context)
                  .alwaysUse24HourFormat,
            );
          }
        }
        return Material(
          color: palette.accentFor(phase),
          child: Stack(
            children: <Widget>[
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Column(
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          IconButton(
                            onPressed: onTogglePin,
                            tooltip: isPinned ? 'Unpin' : 'Pin on top',
                            iconSize: 18,
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              isPinned
                                  ? Icons.push_pin
                                  : Icons.push_pin_outlined,
                              color: palette.onAccent,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              _phaseLabel(phase),
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.onAccent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: onExpand,
                            tooltip: 'Expand (M)',
                            iconSize: 18,
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.open_in_full,
                              color: palette.onAccent,
                            ),
                          ),
                        ],
                      ),
                      Expanded(
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  controller.formattedTime,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    color: palette.onAccent,
                                    fontSize: 34,
                                    fontWeight: FontWeight.w300,
                                    letterSpacing: 1,
                                    fontFeatures: <FontFeature>[
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                if (activeTask != null)
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 260,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: <Widget>[
                                        Flexible(
                                          child: Text(
                                            activeTask.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: palette.onAccent,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          ' · $remaining left'
                                          '${formattedFinish != null ? ' · $formattedFinish' : ''}',
                                          maxLines: 1,
                                          softWrap: false,
                                          style: TextStyle(
                                            color: palette.onAccent.withValues(
                                              alpha: 0.85,
                                            ),
                                            fontSize: 11,
                                            fontFeatures: <FontFeature>[
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else if (taskTitle != null &&
                                    taskTitle.isNotEmpty)
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 260,
                                    ),
                                    child: Text(
                                      taskTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: palette.onAccent,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      _buildControls(palette),
                    ],
                  ),
                ),
              ),
              if (!showCelebration && controller.runState != TimerRunState.idle)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: SizedBox(
                    key: const ValueKey<String>('mini_timer_progress'),
                    height: 3,
                    width: double.infinity,
                    child: ColoredBox(
                      color: palette.onAccent.withValues(alpha: 0.2),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: AnimatedFractionallySizedBox(
                          duration: const Duration(milliseconds: 300),
                          widthFactor: controller.progress,
                          heightFactor: 1.0,
                          child: ColoredBox(
                            color: palette.onAccent.withValues(alpha: 0.9),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildControls(AppPalette palette) {
    if (showCelebration) {
      return _CelebrationControls(
        onDismiss: onDismissCelebration ?? () {},
        palette: palette,
      ).build();
    }

    final bool isBreak = controller.phase != TimerPhase.pomodoro;

    if (isBreak) {
      // Breaks never pause: they only start, skip, or stop.
      if (controller.runState == TimerRunState.idle) {
        return _buttonRow(<Widget>[
          _actionButton('START', Icons.play_arrow, controller.start, palette),
          _actionButton(
            'SKIP',
            Icons.fast_forward,
            controller.skipPhase,
            palette,
          ),
        ]);
      }
      return _buttonRow(<Widget>[
        _actionButton(
          'SKIP',
          Icons.fast_forward,
          controller.skipPhase,
          palette,
        ),
        _actionButton('STOP', Icons.stop, controller.stop, palette),
      ]);
    }

    late final String primaryLabel;
    late final IconData primaryIcon;
    late final VoidCallback primaryAction;

    switch (controller.runState) {
      case TimerRunState.idle:
        primaryLabel = 'START';
        primaryIcon = Icons.play_arrow;
        primaryAction = controller.start;
      case TimerRunState.running:
        primaryLabel = 'PAUSE';
        primaryIcon = Icons.pause;
        primaryAction = controller.pause;
      case TimerRunState.paused:
        primaryLabel = 'RESUME';
        primaryIcon = Icons.play_arrow;
        primaryAction = controller.resume;
    }

    final bool canStop = controller.runState != TimerRunState.idle;

    return _buttonRow(<Widget>[
      _actionButton(primaryLabel, primaryIcon, primaryAction, palette),
      _actionButton(
        'STOP',
        Icons.stop,
        canStop ? controller.stop : null,
        palette,
      ),
    ]);
  }

  Widget _buttonRow(List<Widget> children) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (int i = 0; i < children.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 4),
          children[i],
        ],
      ],
    );
  }

  Widget _actionButton(
    String label,
    IconData icon,
    VoidCallback? onPressed,
    AppPalette palette,
  ) {
    // PressableScale wraps the button without owning the callback so the
    // action fires exactly once (see PressableScale docs).
    return PressableScale(
      child: TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: palette.onAccent,
          disabledForegroundColor: palette.onAccent.withValues(alpha: 0.5),
          visualDensity: VisualDensity.compact,
        ),
        icon: Icon(icon, size: 18),
        label: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
          ),
        ),
      ),
    );
  }
}

class _CelebrationControls {
  const _CelebrationControls({
    required this.onDismiss,
    required this.palette,
  });

  final VoidCallback onDismiss;
  final AppPalette palette;

  Widget build() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.check_circle_outline,
                size: 16,
                color: palette.onAccent,
              ),
              const SizedBox(height: 2),
              Text(
                'All tasks complete!',
                style: TextStyle(
                  color: palette.onAccent,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 2),
              PressableScale(
                child: OutlinedButton(
                  onPressed: onDismiss,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: palette.onAccent,
                    side: BorderSide(color: palette.onAccent, width: 1.5),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                  ),
                  child: const Text(
                    'OK',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
