import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_tracker/models/timer_models.dart';
import 'package:pomodoro_tracker/state/timer_controller.dart';

void main() {
  group('TimerController', () {
    test('starts idle at 25:00 in the pomodoro phase', () {
      final controller = TimerController();

      expect(controller.phase, TimerPhase.pomodoro);
      expect(controller.runState, TimerRunState.idle);
      expect(controller.formattedTime, '25 : 00');
      expect(controller.completedToday, 0);
      expect(controller.completedInCycle, 0);
      expect(controller.phaseHeaderLabel, 'POMODORO 1 (1)');

      controller.dispose();
    });

    test('start -> pause -> resume -> stop state transitions', () {
      final controller = TimerController();

      controller.start();
      expect(controller.runState, TimerRunState.running);

      controller.pause();
      expect(controller.runState, TimerRunState.paused);

      controller.resume();
      expect(controller.runState, TimerRunState.running);

      controller.stop();
      expect(controller.runState, TimerRunState.idle);
      expect(controller.formattedTime, '25 : 00');

      controller.dispose();
    });

    test('tick() countdown auto-transitions pomodoro -> shortBreak', () {
      final controller = TimerController(
        settings: const TimerSettings(
          pomodoroMinutes: 1,
          shortBreakMinutes: 1,
          autoStartBreaks: false,
        ),
      );

      controller.start();
      for (int i = 0; i < 60; i++) {
        controller.tick();
      }

      expect(controller.phase, TimerPhase.shortBreak);
      expect(controller.runState, TimerRunState.idle);
      expect(controller.completedToday, 1);
      expect(controller.completedInCycle, 1);
      expect(controller.formattedTime, '01 : 00');
      expect(controller.phaseHeaderLabel, 'SHORT BREAK');

      controller.dispose();
    });

    test('reaches longBreak after longBreakDelay pomodoros', () {
      final controller = TimerController(
        settings: const TimerSettings(
          pomodoroMinutes: 1,
          shortBreakMinutes: 1,
          longBreakMinutes: 2,
          longBreakDelay: 2,
          autoStartBreaks: false,
          autoStartPomodoros: false,
        ),
      );

      // First pomodoro -> short break.
      controller.start();
      for (int i = 0; i < 60; i++) {
        controller.tick();
      }
      expect(controller.phase, TimerPhase.shortBreak);
      expect(controller.completedInCycle, 1);

      // Second pomodoro -> long break (delay reached, cycle resets).
      controller.selectPhase(TimerPhase.pomodoro);
      controller.start();
      for (int i = 0; i < 60; i++) {
        controller.tick();
      }

      expect(controller.phase, TimerPhase.longBreak);
      expect(controller.completedToday, 2);
      expect(controller.completedInCycle, 0);
      expect(controller.formattedTime, '02 : 00');

      controller.dispose();
    });

    test('skipping a break auto-starts the next pomodoro', () {
      final controller = TimerController(
        settings: const TimerSettings(
          pomodoroMinutes: 1,
          shortBreakMinutes: 5,
          autoStartPomodoros: true,
        ),
      );

      bool phaseCompletedFired = false;
      controller.onPhaseCompleted = (phase, durationMinutes) {
        phaseCompletedFired = true;
      };

      controller.selectPhase(TimerPhase.shortBreak);
      controller.start();
      controller.skipPhase();

      expect(controller.phase, TimerPhase.pomodoro);
      expect(controller.runState, TimerRunState.running);
      expect(controller.remainingSeconds, 60);
      expect(controller.completedToday, 0);
      expect(phaseCompletedFired, isFalse);

      controller.dispose();
    });

    test('skipping a break stays idle without autoStartPomodoros', () {
      final controller = TimerController(
        settings: const TimerSettings(
          pomodoroMinutes: 1,
          shortBreakMinutes: 5,
          autoStartPomodoros: false,
        ),
      );

      controller.selectPhase(TimerPhase.shortBreak);
      controller.start();
      controller.skipPhase();

      expect(controller.phase, TimerPhase.pomodoro);
      expect(controller.runState, TimerRunState.idle);
      expect(controller.remainingSeconds, 60);

      controller.dispose();
    });

    test('empty task queue prevents auto-starting the next phase', () {
      final controller = TimerController(
        settings: const TimerSettings(
          pomodoroMinutes: 1,
          shortBreakMinutes: 5,
          autoStartBreaks: true,
        ),
      );

      controller.setHasPendingTasks(false);
      expect(controller.hasPendingTasks, isFalse);

      controller.start();
      for (int i = 0; i < 60; i++) {
        controller.tick();
      }

      expect(controller.phase, TimerPhase.shortBreak);
      expect(controller.runState, TimerRunState.idle);
      expect(controller.remainingSeconds, 300);
      expect(controller.completedToday, 1);

      controller.dispose();
    });

    test('logicalDayKey honors the day start hour', () {
      expect(logicalDayKey(DateTime(2026, 12, 2, 3, 30), 4), '2026-12-01');
      expect(logicalDayKey(DateTime(2026, 12, 2, 4, 0), 4), '2026-12-02');
      expect(logicalDayKey(DateTime(2026, 12, 2, 0, 30), 0), '2026-12-02');
    });

    test('resetDailyCycle clears counters and returns to pomodoro', () {
      final controller = TimerController(
        settings: const TimerSettings(
          pomodoroMinutes: 1,
          shortBreakMinutes: 1,
          longBreakDelay: 2,
          autoStartBreaks: false,
          autoStartPomodoros: false,
        ),
      );

      controller.start();
      for (int i = 0; i < 60; i++) {
        controller.tick();
      }
      expect(controller.completedToday, 1);
      expect(controller.completedInCycle, 1);
      expect(controller.phase, TimerPhase.shortBreak);

      controller.resetDailyCycle();

      expect(controller.completedToday, 0);
      expect(controller.completedInCycle, 0);
      expect(controller.phase, TimerPhase.pomodoro);
      expect(controller.formattedTime, '01 : 00');

      controller.dispose();
    });

    test('resetDailyCycle can seed a new day and preserve cycle progress', () {
      final controller = TimerController(
        settings: const TimerSettings(
          pomodoroMinutes: 1,
          shortBreakMinutes: 1,
          longBreakDelay: 4,
          autoStartBreaks: false,
          autoStartPomodoros: false,
        ),
      );

      // Two completed pomodoros, each followed by its short break.
      for (int round = 0; round < 2; round++) {
        controller.start();
        for (int i = 0; i < 60; i++) {
          controller.tick();
        }
        controller.start();
        for (int i = 0; i < 60; i++) {
          controller.tick();
        }
      }
      expect(controller.completedToday, 2);
      expect(controller.completedInCycle, 2);

      controller.resetDailyCycle(completedToday: 1, completedInCycle: null);

      // The session that crossed the day boundary is the new day's first
      // pomodoro, while long-break progress belongs to the same streak.
      expect(controller.completedToday, 1);
      expect(controller.completedInCycle, 2);

      controller.dispose();
    });

    test('resetDailyCycle leaves an active session running', () {
      final controller = TimerController(
        settings: const TimerSettings(pomodoroMinutes: 30),
      );

      controller.start();
      controller.resetDailyCycle();

      expect(controller.runState, TimerRunState.running);
      expect(controller.phase, TimerPhase.pomodoro);
      expect(controller.completedToday, 0);

      controller.dispose();
    });

    test('autoStartBreaks transitions into a running short break', () {
      final controller = TimerController(
        settings: const TimerSettings(
          pomodoroMinutes: 1,
          shortBreakMinutes: 5,
          autoStartBreaks: true,
        ),
      );

      controller.start();
      for (int i = 0; i < 60; i++) {
        controller.tick();
      }

      expect(controller.phase, TimerPhase.shortBreak);
      expect(controller.runState, TimerRunState.running);
      expect(controller.remainingSeconds, 300);

      controller.tick();
      expect(controller.remainingSeconds, 299);

      controller.dispose();
    });

    test('onPhaseCompleted fires with the finished phase and duration', () {
      final controller = TimerController(
        settings: const TimerSettings(
          pomodoroMinutes: 1,
          autoStartBreaks: false,
        ),
      );

      TimerPhase? reportedPhase;
      int? reportedDuration;
      controller.onPhaseCompleted = (phase, durationMinutes) {
        reportedPhase = phase;
        reportedDuration = durationMinutes;
      };

      controller.start();
      for (int i = 0; i < 60; i++) {
        controller.tick();
      }

      expect(reportedPhase, TimerPhase.pomodoro);
      expect(reportedDuration, 1);

      controller.dispose();
    });

    test(
      'progress is 0.0 idle, 0.0 after start, 0.5 halfway, 0.0 after stop',
      () {
        final controller = TimerController(
          settings: const TimerSettings(
            pomodoroMinutes: 1,
            shortBreakMinutes: 1,
            autoStartBreaks: false,
          ),
        );

        expect(controller.progress, 0.0);

        controller.start();
        expect(controller.progress, 0.0);

        for (int i = 0; i < 30; i++) {
          controller.tick();
        }
        expect(controller.progress, 0.5);

        controller.stop();
        expect(controller.progress, 0.0);

        controller.dispose();
      },
    );
  });

  group('wall-clock syncWithClock', () {
    test('advancing the fake clock by 15s subtracts exactly 15s', () {
      DateTime fakeNow = DateTime(2026, 3, 11, 12);
      final controller = TimerController(
        settings: const TimerSettings(
          pomodoroMinutes: 1,
          shortBreakMinutes: 1,
          autoStartBreaks: false,
        ),
        clock: () => fakeNow,
      );

      controller.start();
      expect(controller.remainingSeconds, 60);

      fakeNow = fakeNow.add(const Duration(seconds: 15));
      controller.syncWithClock();
      expect(controller.remainingSeconds, 45);

      controller.dispose();
    });

    test('crossing the 60s threshold fires onOneMinuteLeft exactly once', () {
      DateTime fakeNow = DateTime(2026, 3, 11, 12);
      final controller = TimerController(
        settings: const TimerSettings(
          pomodoroMinutes: 2,
          shortBreakMinutes: 1,
          autoStartBreaks: false,
        ),
        clock: () => fakeNow,
      );

      int oneMinuteLeftCalls = 0;
      controller.onOneMinuteLeft = () => oneMinuteLeftCalls += 1;

      controller.start();
      fakeNow = fakeNow.add(const Duration(seconds: 50));
      controller.syncWithClock();
      expect(controller.remainingSeconds, 70);
      expect(oneMinuteLeftCalls, 0);

      // One jump straight across the threshold (70s -> 55s).
      fakeNow = fakeNow.add(const Duration(seconds: 15));
      controller.syncWithClock();
      expect(controller.remainingSeconds, 55);
      expect(oneMinuteLeftCalls, 1);

      // Further stalls must not re-fire it.
      fakeNow = fakeNow.add(const Duration(seconds: 10));
      controller.syncWithClock();
      expect(oneMinuteLeftCalls, 1);

      controller.dispose();
    });

    test('advancing past the full duration completes the phase', () {
      DateTime fakeNow = DateTime(2026, 3, 11, 12);
      final controller = TimerController(
        settings: const TimerSettings(
          pomodoroMinutes: 1,
          shortBreakMinutes: 1,
          autoStartBreaks: false,
          autoStartPomodoros: false,
        ),
        clock: () => fakeNow,
      );

      TimerPhase? completed;
      controller.onPhaseCompleted = (TimerPhase phase, int duration) =>
          completed = phase;

      controller.start();
      fakeNow = fakeNow.add(const Duration(seconds: 61));
      controller.syncWithClock();

      expect(completed, TimerPhase.pomodoro);
      expect(controller.phase, TimerPhase.shortBreak);
      expect(controller.remainingSeconds, 60);
      expect(controller.runState, TimerRunState.idle);

      controller.dispose();
    });

    test('pause clears the target so a stall does not eat remaining time', () {
      DateTime fakeNow = DateTime(2026, 3, 11, 12);
      final controller = TimerController(
        settings: const TimerSettings(
          pomodoroMinutes: 1,
          shortBreakMinutes: 1,
          autoStartBreaks: false,
        ),
        clock: () => fakeNow,
      );

      controller.start();
      fakeNow = fakeNow.add(const Duration(seconds: 10));
      controller.syncWithClock();
      expect(controller.remainingSeconds, 50);

      controller.pause();
      fakeNow = fakeNow.add(const Duration(minutes: 10));
      controller.syncWithClock();
      expect(controller.remainingSeconds, 50);

      controller.resume();
      expect(controller.remainingSeconds, 50);
      fakeNow = fakeNow.add(const Duration(seconds: 20));
      controller.syncWithClock();
      expect(controller.remainingSeconds, 30);

      controller.dispose();
    });

    test('skipPhase from idle advances the phase and stays idle', () {
      final controller = TimerController(
        settings: const TimerSettings(
          pomodoroMinutes: 25,
          shortBreakMinutes: 5,
        ),
      );

      controller.skipPhase();
      expect(controller.phase, TimerPhase.shortBreak);
      expect(controller.runState, TimerRunState.idle);
      expect(controller.formattedTime, '05 : 00');

      controller.skipPhase();
      expect(controller.phase, TimerPhase.pomodoro);
      expect(controller.runState, TimerRunState.idle);
      expect(controller.formattedTime, '25 : 00');

      controller.dispose();
    });

    test('doneEarly is a no-op from idle and selectPhase cancels a run', () {
      final controller = TimerController(
        settings: const TimerSettings(pomodoroMinutes: 25),
      );

      controller.doneEarly();
      expect(controller.phase, TimerPhase.pomodoro);
      expect(controller.runState, TimerRunState.idle);
      expect(controller.formattedTime, '25 : 00');

      controller.start();
      controller.selectPhase(TimerPhase.longBreak);
      expect(controller.phase, TimerPhase.longBreak);
      expect(controller.runState, TimerRunState.idle);
      expect(controller.formattedTime, '15 : 00');

      controller.dispose();
    });

    test('skipPhase from paused advances without auto-starting', () {
      final controller = TimerController(
        settings: const TimerSettings(
          pomodoroMinutes: 1,
          shortBreakMinutes: 1,
          autoStartBreaks: true,
        ),
      );

      controller.start();
      controller.pause();
      controller.skipPhase();
      expect(controller.phase, TimerPhase.shortBreak);
      expect(controller.runState, TimerRunState.idle);

      controller.dispose();
    });
  });
}
