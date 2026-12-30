import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_tracker/models/stats_models.dart';
import 'package:pomodoro_tracker/models/timer_models.dart';
import 'package:pomodoro_tracker/services/local_storage_service.dart';
import 'package:pomodoro_tracker/state/stats_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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
        categoryId: 'work',
        completedAt: DateTime(2026, 3, 10, 8),
      );

      final String csv = controller.toCsv();
      final List<String> lines = csv.trim().split('\n');

      expect(
        lines.first,
        'id,completed_at,phase,duration_minutes,category,task_title,note',
      );
      expect(lines.length, 2);
      expect(lines[1], endsWith(',work,"Say ""hi""",'));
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

  group('StatsController session notes', () {
    test('updateSessionNote sets a trimmed note and persists it', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final StatsController controller = StatsController(
        storage: LocalStorageService(),
      );
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 10, 8),
      );
      final String sessionId = controller.recentRecords.single.id;

      await controller.updateSessionNote(
        sessionId,
        '  Deep work, zero blockers  ',
      );
      expect(controller.recentRecords.single.note, 'Deep work, zero blockers');

      // The trimmed note survives persistence.
      await pumpEventQueue();
      final List<PomodoroSessionRecord> stored =
          await LocalStorageService().loadStats();
      expect(stored.single.note, 'Deep work, zero blockers');

      controller.dispose();
    });

    test('updateSessionNote clears on null and whitespace-only input', () async {
      final StatsController controller = StatsController();
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 10, 8),
      );
      final String sessionId = controller.recentRecords.single.id;

      await controller.updateSessionNote(sessionId, 'Ship it');
      expect(controller.recentRecords.single.note, 'Ship it');

      await controller.updateSessionNote(sessionId, null);
      expect(controller.recentRecords.single.note, isNull);

      await controller.updateSessionNote(sessionId, 'Again');
      await controller.updateSessionNote(sessionId, '   ');
      expect(controller.recentRecords.single.note, isNull);

      controller.dispose();
    });

    test('updateSessionNote is a silent no-op for unknown session ids', () async {
      final StatsController controller = StatsController();
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 10, 8),
      );

      int notifications = 0;
      controller.addListener(() => notifications++);
      await controller.updateSessionNote('no-such-id', 'Hello');

      expect(notifications, 0);
      expect(controller.recentRecords.single.note, isNull);

      controller.dispose();
    });

    test('toCsv appends the note column with RFC 4180 escaping', () async {
      final StatsController controller = StatsController();
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        taskTitle: 'Fixed "bug", part 2',
        categoryId: 'work',
        completedAt: DateTime(2026, 3, 10, 8),
      );
      final String sessionId = controller.recentRecords.single.id;
      await controller.updateSessionNote(sessionId, 'Ship it, fast');

      final List<String> lines = controller.toCsv().trim().split('\n');
      expect(
        lines.first,
        'id,completed_at,phase,duration_minutes,category,task_title,note',
      );
      // Commas and quotes force quoting; internal quotes are doubled.
      expect(lines[1], endsWith(',"Fixed ""bug"", part 2","Ship it, fast"'));

      // A newline inside a note stays inside one quoted cell.
      final StatsController multiline = StatsController();
      multiline.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 10, 8),
      );
      await multiline.updateSessionNote(
        multiline.recentRecords.single.id,
        'line1\nline2',
      );
      expect(multiline.toCsv(), contains(',"line1\nline2"\n'));

      // Null notes and categories export as empty cells.
      final StatsController bare = StatsController();
      bare.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 10, 8),
      );
      expect(bare.toCsv().trim().split('\n')[1], endsWith('25,,,'));

      controller.dispose();
      multiline.dispose();
      bare.dispose();
    });
  });

  group('StatsController focus heatmap (step 12)', () {
    test('focusHeatmapCells returns weeks*7 cells ending on logical today', () {
      final StatsController controller = StatsController();
      final DateTime now = DateTime(2026, 3, 10, 12);
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 10, 8),
      );
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 30,
        completedAt: DateTime(2026, 3, 10, 9),
      );
      // Same-day break: never counted in minutes or pomodoros.
      controller.recordSession(
        phase: TimerPhase.shortBreak,
        durationMinutes: 5,
        completedAt: DateTime(2026, 3, 10, 10),
      );
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 1, 5, 8),
      );

      final List<DailyFocusCell> cells = controller.focusHeatmapCells(
        weeks: 12,
        now: now,
      );
      expect(cells.length, 84);
      expect(cells.last.logicalDate, DateTime(2026, 3, 10));
      expect(cells.last.dayKey, logicalDayKey(now, 0));
      expect(cells.last.minutes, 55);
      expect(cells.last.pomodoros, 2);
      // Oldest-first ordering: the first cell is 83 days before the end.
      expect(
        cells.first.logicalDate,
        DateTime(2026, 3, 10).subtract(const Duration(days: 83)),
      );
      final DailyFocusCell jan5 = cells.firstWhere(
        (DailyFocusCell cell) => cell.dayKey == logicalDayKey(DateTime(2026, 1, 5), 0),
      );
      expect(jan5.minutes, 25);
      expect(jan5.pomodoros, 1);
      controller.dispose();
    });

    test('focusHeatmapCells respects the day start hour', () {
      final StatsController controller = StatsController(dayStartHour: 6);
      // 03:00 on March 10 belongs to the logical day of March 9.
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 10, 3),
      );
      final List<DailyFocusCell> cells = controller.focusHeatmapCells(
        weeks: 2,
        now: DateTime(2026, 3, 10, 12),
      );
      expect(cells.length, 14);
      expect(cells.last.logicalDate, DateTime(2026, 3, 10));
      expect(cells.last.minutes, 0);
      final DailyFocusCell mar9 = cells[cells.length - 2];
      expect(mar9.logicalDate, DateTime(2026, 3, 9));
      expect(mar9.minutes, 25);
      controller.dispose();
    });

    test('focusHeatmapCells guards non-positive weeks', () {
      final StatsController controller = StatsController();
      expect(controller.focusHeatmapCells(weeks: 0), isEmpty);
      expect(controller.focusHeatmapCells(weeks: -3), isEmpty);
      controller.dispose();
    });
  });

  group('StatsController category breakdown (step 12)', () {
    test('sorts descending by minutes and shares sum to 1', () {
      final StatsController controller = StatsController();
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 60,
        categoryId: 'deep',
        completedAt: DateTime(2026, 3, 10, 8),
      );
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 40,
        categoryId: 'personal',
        completedAt: DateTime(2026, 3, 9, 8),
      );
      // Break inside the window: ignored.
      controller.recordSession(
        phase: TimerPhase.shortBreak,
        durationMinutes: 10,
        categoryId: 'deep',
        completedAt: DateTime(2026, 3, 10, 9),
      );

      final List<CategoryFocusSummary> breakdown =
          controller.categoryBreakdownInLastDays(
            7,
            now: DateTime(2026, 3, 10, 12),
          );
      expect(breakdown.length, 2);
      expect(breakdown[0].categoryId, 'deep');
      expect(breakdown[0].minutes, 60);
      expect(breakdown[0].pomodoros, 1);
      expect(breakdown[1].categoryId, 'personal');
      expect(breakdown[1].minutes, 40);
      expect(
        breakdown.fold<double>(0, (double s, CategoryFocusSummary c) => s + c.share),
        closeTo(1.0, 1e-9),
      );
      expect(breakdown[0].share, closeTo(0.6, 1e-9));
      controller.dispose();
    });

    test('tie-breaks equal minutes ascending by categoryId', () {
      final StatsController controller = StatsController();
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        categoryId: 'b',
        completedAt: DateTime(2026, 3, 10, 8),
      );
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        categoryId: 'a',
        completedAt: DateTime(2026, 3, 10, 9),
      );
      final List<CategoryFocusSummary> breakdown =
          controller.categoryBreakdownInLastDays(
            7,
            now: DateTime(2026, 3, 10, 12),
          );
      expect(
        breakdown.map((CategoryFocusSummary c) => c.categoryId).toList(),
        <String>['a', 'b'],
      );
      controller.dispose();
    });

    test('windows to logical days and buckets null categories', () {
      final StatsController controller = StatsController();
      // Outside the 7-day window ending 2026-03-10.
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 2, 1, 8),
      );
      controller.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        completedAt: DateTime(2026, 3, 5, 8),
      );
      controller.recordSession(
        phase: TimerPhase.shortBreak,
        durationMinutes: 5,
        completedAt: DateTime(2026, 3, 5, 9),
      );
      final List<CategoryFocusSummary> breakdown =
          controller.categoryBreakdownInLastDays(
            7,
            now: DateTime(2026, 3, 10, 12),
          );
      expect(breakdown.single.categoryId, 'uncategorized');
      expect(breakdown.single.minutes, 25);
      expect(breakdown.single.share, 1.0);
      controller.dispose();
    });

    test('guards non-positive days and empty history', () {
      final StatsController controller = StatsController();
      expect(controller.categoryBreakdownInLastDays(0), isEmpty);
      expect(controller.categoryBreakdownInLastDays(-1), isEmpty);
      expect(
        controller.categoryBreakdownInLastDays(
          7,
          now: DateTime(2026, 3, 10),
        ),
        isEmpty,
      );
      controller.dispose();
    });
  });
}
