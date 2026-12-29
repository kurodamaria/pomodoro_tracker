import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/timer_models.dart';

/// Drives the local pomodoro interval timer.
///
/// The controller owns the single `Timer` used for ticking and is fully
/// local-first: it performs no persistence, network, or authentication work.
/// `tick()` is exposed publicly so the countdown can be advanced
/// deterministically in tests without waiting on wall-clock time.
class TimerController extends ChangeNotifier {
  TimerController({
    TimerSettings settings = const TimerSettings(),
    DateTime Function()? clock,
  }) : _settings = settings,
       _now = clock ?? DateTime.now,
       _remainingSeconds = settings.pomodoroMinutes * 60;

  TimerSettings _settings;
  final DateTime Function() _now;
  TimerPhase _phase = TimerPhase.pomodoro;
  TimerRunState _runState = TimerRunState.idle;
  int _remainingSeconds;
  int _completedInCycle = 0;
  int _completedToday = 0;
  String? _activeTaskTitle;
  Timer? _ticker;
  DateTime? _targetEndTime;

  bool _hasPendingTasks = true;

  /// Whether there is queued TODO work worth looping into the next phase for.
  bool get hasPendingTasks => _hasPendingTasks;

  /// Enables/disables queue-aware auto-start. No-op when unchanged.
  void setHasPendingTasks(bool value) {
    if (_hasPendingTasks == value) {
      return;
    }
    _hasPendingTasks = value;
    notifyListeners();
  }

  /// Called when a phase finishes (naturally, early, or via skip).
  void Function(TimerPhase completedPhase, int durationMinutes)?
  onPhaseCompleted;

  /// Called exactly once when the running countdown reaches 60 seconds.
  VoidCallback? onOneMinuteLeft;

  /// Called on every running second that still has time remaining.
  VoidCallback? onTickSecond;

  TimerSettings get settings => _settings;
  TimerPhase get phase => _phase;
  TimerRunState get runState => _runState;
  int get remainingSeconds => _remainingSeconds;
  int get completedInCycle => _completedInCycle;
  int get completedToday => _completedToday;

  /// Monotonic fraction of the current phase elapsed, clamped to 0.0..1.0.
  ///
  /// Returns 0.0 while idle; advances toward 1.0 as [_remainingSeconds]
  /// counts down.
  double get progress {
    if (_runState == TimerRunState.idle) {
      return 0.0;
    }
    final int totalSeconds = durationMinutesFor(_phase) * 60;
    if (totalSeconds <= 0) {
      return 0.0;
    }
    return ((totalSeconds - _remainingSeconds) / totalSeconds)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  String? get activeTaskTitle => _activeTaskTitle;

  /// The countdown as `MM : SS` with two-digit zero padding.
  String get formattedTime {
    final int minutes = _remainingSeconds ~/ 60;
    final int seconds = _remainingSeconds % 60;
    final String mm = minutes.toString().padLeft(2, '0');
    final String ss = seconds.toString().padLeft(2, '0');
    return '$mm : $ss';
  }

  /// The uppercase phase label shown at the top of the timer card.
  String get phaseHeaderLabel {
    switch (_phase) {
      case TimerPhase.pomodoro:
        return 'POMODORO ${_completedToday + 1} (${_completedInCycle + 1})';
      case TimerPhase.shortBreak:
        return 'SHORT BREAK';
      case TimerPhase.longBreak:
        return 'LONG BREAK';
    }
  }

  /// Duration in minutes configured for [phase].
  int durationMinutesFor(TimerPhase phase) {
    switch (phase) {
      case TimerPhase.pomodoro:
        return _settings.pomodoroMinutes;
      case TimerPhase.shortBreak:
        return _settings.shortBreakMinutes;
      case TimerPhase.longBreak:
        return _settings.longBreakMinutes;
    }
  }

  /// Projects the wall-clock time at which the next long break will begin.
  ///
  /// Starts from the current phase's remaining seconds and adds the duration
  /// of every subsequent pomodoro/short break needed to reach
  /// [TimerSettings.longBreakDelay].
  DateTime estimatedNextLongBreak(DateTime now) {
    int seconds = _remainingSeconds;
    TimerPhase simulatedPhase = _phase;
    int simulatedCompleted = _completedInCycle;

    while (true) {
      if (simulatedPhase == TimerPhase.pomodoro) {
        simulatedCompleted += 1;
        if (simulatedCompleted >= _settings.longBreakDelay) {
          break;
        }
        simulatedPhase = TimerPhase.shortBreak;
        seconds += _settings.shortBreakMinutes * 60;
      } else {
        simulatedPhase = TimerPhase.pomodoro;
        seconds += _settings.pomodoroMinutes * 60;
      }
    }

    return now.add(Duration(seconds: seconds));
  }

  /// Clears the per-day counters. While idle the timer also returns to a
  /// fresh Pomodoro; an active session is never interrupted.
  /// Rolls the daily counters when a new logical day begins.
  ///
  /// [completedToday] seeds the new day's count, used when the session that
  /// crossed the day boundary is itself the first pomodoro of that day.
  /// Pass a null [completedInCycle] to preserve long-break progress, which is
  /// the right behaviour when the boundary was crossed mid-streak: the break
  /// was earned by uninterrupted work, not by a calendar date.
  void resetDailyCycle({int completedToday = 0, int? completedInCycle = 0}) {
    _completedToday = completedToday;
    if (completedInCycle != null) {
      _completedInCycle = completedInCycle;
    }
    if (_runState == TimerRunState.idle) {
      _phase = TimerPhase.pomodoro;
      _resetRemainingForCurrentPhase();
    }
    notifyListeners();
  }

  void _resetRemainingForCurrentPhase() {
    _remainingSeconds = durationMinutesFor(_phase) * 60;
  }

  /// Starts ticking. No-op when already running.
  void start() {
    if (_runState == TimerRunState.running) {
      return;
    }
    _ticker?.cancel();
    _targetEndTime = _now().add(Duration(seconds: _remainingSeconds));
    _ticker = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => syncWithClock(),
    );
    _runState = TimerRunState.running;
    notifyListeners();
  }

  /// Pauses the countdown. Only valid while running.
  void pause() {
    if (_runState != TimerRunState.running) {
      return;
    }
    _ticker?.cancel();
    _ticker = null;
    _targetEndTime = null;
    _runState = TimerRunState.paused;
    notifyListeners();
  }

  /// Resumes the countdown. Only valid while paused.
  void resume() {
    if (_runState != TimerRunState.paused) {
      return;
    }
    _ticker?.cancel();
    _targetEndTime = _now().add(Duration(seconds: _remainingSeconds));
    _ticker = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => syncWithClock(),
    );
    _runState = TimerRunState.running;
    notifyListeners();
  }

  /// Stops and resets the current phase back to idle.
  void stop() {
    _ticker?.cancel();
    _ticker = null;
    _targetEndTime = null;
    _runState = TimerRunState.idle;
    _resetRemainingForCurrentPhase();
    notifyListeners();
  }

  /// Completes the current phase immediately. Valid while running or paused.
  void doneEarly() {
    if (_runState != TimerRunState.running &&
        _runState != TimerRunState.paused) {
      return;
    }
    _ticker?.cancel();
    _ticker = null;
    _targetEndTime = null;
    _completePhase();
  }

  /// Advances to the next phase without counting a completed pomodoro.
  void skipPhase() {
    final bool wasRunning = _runState == TimerRunState.running;
    final bool skippingBreak = _phase != TimerPhase.pomodoro;

    _ticker?.cancel();
    _ticker = null;
    _targetEndTime = null;

    if (_phase == TimerPhase.pomodoro) {
      final int nextCompleted = _completedInCycle + 1;
      _phase = nextCompleted >= _settings.longBreakDelay
          ? TimerPhase.longBreak
          : TimerPhase.shortBreak;
    } else {
      _phase = TimerPhase.pomodoro;
    }

    _runState = TimerRunState.idle;
    _resetRemainingForCurrentPhase();

    if (skippingBreak && _settings.autoStartPomodoros && _hasPendingTasks) {
      start();
    } else if (!skippingBreak &&
        wasRunning &&
        _settings.autoStartBreaks &&
        _hasPendingTasks) {
      start();
    } else {
      notifyListeners();
    }
  }

  /// Jumps directly to [target] phase and resets to idle.
  void selectPhase(TimerPhase target) {
    _ticker?.cancel();
    _ticker = null;
    _targetEndTime = null;
    _phase = target;
    _runState = TimerRunState.idle;
    _resetRemainingForCurrentPhase();
    notifyListeners();
  }

  /// Replaces the active settings, resyncing the countdown when idle.
  void updateSettings(TimerSettings next) {
    _settings = next;
    if (_runState == TimerRunState.idle) {
      _resetRemainingForCurrentPhase();
    }
    notifyListeners();
  }

  /// Sets the optional title of the task currently being focused on.
  void setActiveTaskTitle(String? title) {
    _activeTaskTitle = title;
    notifyListeners();
  }

  /// Reconciles the countdown with the wall clock.
  ///
  /// Runs on a 500ms heartbeat while a phase is running and again on
  /// `AppLifecycleState.resumed`, so throttled or suspended windows never
  /// drift: the displayed second only changes when [_targetEndTime] says it
  /// should, and listeners are notified at most once per second.
  void syncWithClock() {
    if (_runState != TimerRunState.running || _targetEndTime == null) {
      return;
    }

    final int remainingMs = _targetEndTime!.difference(_now()).inMilliseconds;
    final int nextRemaining = remainingMs <= 0
        ? 0
        : (remainingMs / 1000.0).ceil();

    if (nextRemaining <= 0) {
      _ticker?.cancel();
      _ticker = null;
      _targetEndTime = null;
      _remainingSeconds = 0;
      _completePhase();
      return;
    }

    if (nextRemaining == _remainingSeconds) {
      return;
    }

    final int previous = _remainingSeconds;
    _remainingSeconds = nextRemaining;

    onTickSecond?.call();
    if (previous > 60 && _remainingSeconds <= 60) {
      onOneMinuteLeft?.call();
    }
    notifyListeners();
  }

  /// Advances the countdown by one second.
  ///
  /// Public so tests can drive the timer without real time passing.
  void tick() {
    if (_runState != TimerRunState.running) {
      return;
    }

    _remainingSeconds -= 1;
    if (_remainingSeconds <= 0) {
      _ticker?.cancel();
      _ticker = null;
      _targetEndTime = null;
      _completePhase();
    } else {
      _targetEndTime = _now().add(Duration(seconds: _remainingSeconds));
      onTickSecond?.call();
      if (_remainingSeconds == 60) {
        onOneMinuteLeft?.call();
      }
      notifyListeners();
    }
  }

  void _completePhase() {
    final TimerPhase completedPhase = _phase;
    final int completedDuration = durationMinutesFor(completedPhase);

    if (completedPhase == TimerPhase.pomodoro) {
      _completedToday += 1;
      _completedInCycle += 1;
      if (_completedInCycle >= _settings.longBreakDelay) {
        _completedInCycle = 0;
        _phase = TimerPhase.longBreak;
      } else {
        _phase = TimerPhase.shortBreak;
      }

      _remainingSeconds = durationMinutesFor(_phase) * 60;
      _runState = TimerRunState.idle;
      if (_settings.autoStartBreaks && _hasPendingTasks) {
        start();
      } else {
        notifyListeners();
      }
    } else {
      _phase = TimerPhase.pomodoro;
      _remainingSeconds = durationMinutesFor(_phase) * 60;
      _runState = TimerRunState.idle;
      if (_settings.autoStartPomodoros && _hasPendingTasks) {
        start();
      } else {
        notifyListeners();
      }
    }

    // Fire last, so listeners observe the already-active next phase.
    onPhaseCompleted?.call(completedPhase, completedDuration);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _ticker = null;
    _targetEndTime = null;
    super.dispose();
  }
}
