import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_tracker/models/task_models.dart';
import 'package:pomodoro_tracker/models/timer_models.dart';
import 'package:pomodoro_tracker/state/stats_controller.dart';

void main() {
  group('StatsController', () {
    test('recordSession appends records newest-first', () {
      final controller = StatsController();
      final DateTime base = DateTime(2026, 1, 1, 9);

      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: base,
      );
      controller.recordSession(
        phase: TimerPhase.shortBreak,
        durationMinutes: 5,
        completedAt: base.add(const Duration(hours: 1)),
      );

      expect(controller.recentRecords.length, 2);
      expect(controller.recentRecords.first.phase, TimerPhase.shortBreak);
      expect(controller.recentRecords.last.phase, TimerPhase.pomodoro);
    });

    test('pomodorosOnDate counts only pomodoros on the local day', () {
      final controller = StatsController();
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 10, 8),
      );
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 10, 18),
      );
      controller.recordSession(
        phase: TimerPhase.shortBreak,
        durationMinutes: 5,
        completedAt: DateTime(2026, 3, 10, 9),
      );
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 11, 8),
      );

      expect(controller.pomodorosOnDate(DateTime(2026, 3, 10)), 2);
      expect(controller.focusMinutesOnDate(DateTime(2026, 3, 10)), 50);
    });

    test('toCsv escapes double quotes in task titles', () {
      final controller = StatsController();
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        taskTitle: 'Say "hi"',
        category: TaskCategory.work,
        completedAt: DateTime(2026, 3, 10, 8),
      );

      final String csv = controller.toCsv();
      final List<String> lines = csv.trim().split('\n');

      expect(
        lines.first,
        'id,completed_at,phase,duration_minutes,category,task_title',
      );
      expect(lines.length, 2);
      expect(lines[1], endsWith(',work,"Say ""hi"""'));
    });

    test('clearHistory removes every record', () {
      final controller = StatsController();
      controller.recordSession(phase: TimerPhase.pomodoro, durationMinutes: 25);
      controller.clearHistory();
      expect(controller.recentRecords, isEmpty);
    });

    test('dailyFocusMinutesSeries returns days entries oldest-first', () {
      final controller = StatsController();
      final DateTime now = DateTime(2026, 3, 10, 12);

      // Day 1 (March 8): 25 min + 50 min pomodoros = 75 minutes
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 8, 8),
      );
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 50,
        completedAt: DateTime(2026, 3, 8, 9),
      );
      // Day 1 also has a short break (5 min) that should be excluded
      controller.recordSession(
        phase: TimerPhase.shortBreak,
        durationMinutes: 5,
        completedAt: DateTime(2026, 3, 8, 10),
      );

      // Day 2 (March 9): no pomodoros = 0 minutes
      // (no records for this day)

      // Day 3 (March 10): 30 min pomodoro
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 30,
        completedAt: DateTime(2026, 3, 10, 8),
      );

      final List<MapEntry<DateTime, int>> series = controller
          .dailyFocusMinutesSeries(3, now: now);

      // Verify 3 entries, oldest first
      expect(series.length, 3);
      expect(series.first.key, DateTime(2026, 3, 8));
      expect(series.first.value, 75); // 25 + 50 minutes
      expect(series[1].key, DateTime(2026, 3, 9));
      expect(series[1].value, 0); // No pomodoros
      expect(series[2].key, DateTime(2026, 3, 10));
      expect(series[2].value, 30); // 30 minutes
    });
  });

  group('StatsController logical day start', () {
    test('pomodorosOnDate honours the day start hour after midnight', () {
      final controller = StatsController(dayStartHour: 4);
      // 01:30 belongs to the previous logical day when a day starts at 04:00.
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 10, 1, 30),
      );
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 10, 9),
      );

      // 02:00 is still part of March 9; 09:00 is March 10.
      expect(controller.pomodorosOnDate(DateTime(2026, 3, 10, 2)), 1);
      expect(controller.pomodorosOnDate(DateTime(2026, 3, 10, 9)), 1);
      expect(controller.pomodorosOnDate(DateTime(2026, 3, 9, 12)), 1);
      expect(controller.focusMinutesOnDate(DateTime(2026, 3, 9, 12)), 25);
    });

    test('daily series label the logical day, not the calendar midnight', () {
      final controller = StatsController(dayStartHour: 4);
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 10, 1, 30),
      );

      final List<MapEntry<DateTime, int>> series = controller
          .dailyFocusMinutesSeries(3, now: DateTime(2026, 3, 10, 3));

      // At 03:00 on March 10 the current logical day is still March 9, so the
      // newest bar is March 9 and it owns the 01:30 session.
      expect(series.length, 3);
      expect(series.first.key, DateTime(2026, 3, 7));
      expect(series[1].key, DateTime(2026, 3, 8));
      expect(series[2].key, DateTime(2026, 3, 9));
      expect(series[2].value, 25);
    });

    test('syncSettings rebuckets existing records and notifies listeners', () {
      final controller = StatsController();
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 10, 1, 30),
      );

      expect(controller.pomodorosOnDate(DateTime(2026, 3, 10, 2)), 1);

      int notifications = 0;
      controller.addListener(() => notifications++);
      controller.syncSettings(const TimerSettings(dayStartHour: 4));

      expect(notifications, 1);
      // Before the sync the calendar day owned it, afterwards the session
      // belongs to March 9 and March 10 no longer counts it.
      expect(controller.pomodorosOnDate(DateTime(2026, 3, 10, 5)), 0);
      expect(controller.pomodorosOnDate(DateTime(2026, 3, 9, 12)), 1);
    });

    test('currentStreak is 0 when there are no pomodoros', () {
      final controller = StatsController();
      controller.recordSession(
        phase: TimerPhase.shortBreak,
        durationMinutes: 5,
        completedAt: DateTime(2026, 3, 10, 9),
      );

      expect(controller.currentStreak(now: DateTime(2026, 3, 11, 12)), 0);

      controller.dispose();
    });

    test('currentStreak counts consecutive days ending today', () {
      final controller = StatsController();
      for (final DateTime day in <DateTime>[
        DateTime(2026, 3, 9, 9),
        DateTime(2026, 3, 10, 9),
        DateTime(2026, 3, 11, 9),
      ]) {
        controller.recordSession(
          phase: TimerPhase.pomodoro,
          durationMinutes: 25,
          completedAt: day,
        );
      }

      expect(controller.currentStreak(now: DateTime(2026, 3, 11, 12)), 3);

      controller.dispose();
    });

    test('currentStreak preserves the streak when today has none yet', () {
      final controller = StatsController();
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 9, 9),
      );
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 10, 9),
      );

      // 8 AM before the first pomodoro: yesterday still counts.
      expect(controller.currentStreak(now: DateTime(2026, 3, 11, 8)), 2);

      controller.dispose();
    });

    test('currentStreak stops at the first gap', () {
      final controller = StatsController();
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 9, 9),
      );
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 11, 9),
      );

      expect(controller.currentStreak(now: DateTime(2026, 3, 11, 12)), 1);

      controller.dispose();
    });

    test('currentStreak ignores non-pomodoro phases', () {
      final controller = StatsController();
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 11, 9),
      );
      controller.recordSession(
        phase: TimerPhase.shortBreak,
        durationMinutes: 5,
        completedAt: DateTime(2026, 3, 10, 9),
      );
      controller.recordSession(
        phase: TimerPhase.longBreak,
        durationMinutes: 15,
        completedAt: DateTime(2026, 3, 9, 9),
      );

      expect(controller.currentStreak(now: DateTime(2026, 3, 11, 12)), 1);

      controller.dispose();
    });

    test('currentStreak respects a non-zero dayStartHour', () {
      // 01:30 belongs to the previous logical day when the day starts at 04:00.
      final lateNight = StatsController(dayStartHour: 4);
      lateNight.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 10, 23),
      );
      lateNight.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 11, 1, 30),
      );

      // Both sessions fall in the same logical day (2026-03-10).
      expect(lateNight.currentStreak(now: DateTime(2026, 3, 11, 2)), 1);
      lateNight.dispose();

      // With a midnight boundary they are two separate days.
      final midnight = StatsController();
      midnight.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 10, 23),
      );
      midnight.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 11, 1, 30),
      );
      expect(midnight.currentStreak(now: DateTime(2026, 3, 11, 2)), 2);
      midnight.dispose();
    });

    test('dailyAverageMinutesInLastDays averages across the window', () {
      final controller = StatsController();
      for (int i = 6; i >= 0; i--) {
        controller.recordSession(
          phase: TimerPhase.pomodoro,
          durationMinutes: 20,
          completedAt: DateTime(2026, 3, 11).subtract(Duration(days: i)),
        );
      }

      expect(
        controller.dailyAverageMinutesInLastDays(
          7,
          now: DateTime(2026, 3, 11, 12),
        ),
        20,
      );
      expect(controller.dailyAverageMinutesInLastDays(0), 0);

      controller.dispose();
    });
  });
}
