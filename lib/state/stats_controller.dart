import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/stats_models.dart';
import '../models/timer_models.dart';
import '../services/local_storage_service.dart';

/// Local-only store of completed focus sessions.
///
/// Sessions are persisted on-device only: no login, sync, or remote
/// leaderboard is involved.
class StatsController extends ChangeNotifier {
  StatsController({this._storage, int dayStartHour = 0})
    : _dayStartHour = dayStartHour.clamp(0, 23);

  final LocalStorageService? _storage;
  final List<PomodoroSessionRecord> _records = <PomodoroSessionRecord>[];

  /// Hour (0..23) at which a counting day begins, mirrored from the user's
  /// persisted settings so stats bucket days exactly like the timer rollover.
  int _dayStartHour;
  int _idSeed = 0;
  bool _disposed = false;

  /// Applies persisted [TimerSettings] that affect day bucketing.
  void syncSettings(TimerSettings settings) {
    final int hour = settings.dayStartHour.clamp(0, 23);
    if (hour == _dayStartHour) {
      return;
    }
    _dayStartHour = hour;
    notifyListeners();
  }

  /// Loads persisted sessions, if any, then notifies listeners.
  Future<void> hydrate() async {
    final List<PomodoroSessionRecord> stored =
        await _storage?.loadStats() ?? const <PomodoroSessionRecord>[];
    if (_disposed) {
      return;
    }
    _records
      ..clear()
      ..addAll(stored);
    notifyListeners();
  }

  /// All recorded sessions, newest first.
  List<PomodoroSessionRecord> get recentRecords {
    final List<PomodoroSessionRecord> sorted =
        List<PomodoroSessionRecord>.from(_records)..sort(
          (PomodoroSessionRecord a, PomodoroSessionRecord b) =>
              b.completedAt.compareTo(a.completedAt),
        );
    return List<PomodoroSessionRecord>.unmodifiable(sorted);
  }

  /// Atomically replaces the session history (backup import): updates
  /// in-memory state, persists it, and notifies listeners.
  Future<void> replaceSessions(List<PomodoroSessionRecord> next) async {
    _records
      ..clear()
      ..addAll(next);
    unawaited(_storage?.saveStats(_records));
    notifyListeners();
  }

  /// Appends a completed session and notifies listeners.
  void recordSession({
    required TimerPhase phase,
    required int durationMinutes,
    String? taskId,
    String? taskTitle,
    String? categoryId,
    DateTime? completedAt,
  }) {
    _idSeed += 1;
    _records.add(
      PomodoroSessionRecord(
        id: '${DateTime.now().microsecondsSinceEpoch}-$_idSeed',
        completedAt: completedAt ?? DateTime.now(),
        durationMinutes: durationMinutes,
        phase: phase,
        taskId: taskId,
        taskTitle: taskTitle,
        categoryId: categoryId,
      ),
    );
    _persist();
    notifyListeners();
  }

  /// Sets or clears the reflection note of the session with [sessionId].
  ///
  /// Notes are trimmed; empty or whitespace-only input clears the note back
  /// to null. An unknown [sessionId] is a silent no-op.
  Future<void> updateSessionNote(String sessionId, String? note) async {
    final String? trimmed = note?.trim();
    final String? value =
        (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    final int index = _records.indexWhere(
      (PomodoroSessionRecord record) => record.id == sessionId,
    );
    if (index < 0) {
      return;
    }
    _records[index] = _records[index].copyWith(
      note: value,
      clearNote: value == null,
    );
    _persist();
    notifyListeners();
  }

  /// Count of pomodoro sessions completed within the logical day that
  /// contains [date] (a day may start at a non-midnight hour).
  int pomodorosOnDate(DateTime date) {
    return _pomodorosOnKey(_keyForTimestamp(date)).length;
  }

  /// Focus minutes from pomodoro sessions completed within the logical day
  /// that contains [date].
  int focusMinutesOnDate(DateTime date) {
    return _focusMinutes(_pomodorosOnKey(_keyForTimestamp(date)));
  }

  /// Pomodoro sessions in the last [days] logical days (today inclusive).
  int pomodorosInLastDays(int days, {DateTime? now}) {
    final Set<String> keys = _dayKeys(days, now);
    return _records
        .where(
          (PomodoroSessionRecord record) =>
              record.phase == TimerPhase.pomodoro &&
              keys.contains(_keyForTimestamp(record.completedAt)),
        )
        .length;
  }

  /// Focus minutes in the last [days] logical days (today inclusive).
  int focusMinutesInLastDays(int days, {DateTime? now}) {
    final Set<String> keys = _dayKeys(days, now);
    return _records
        .where(
          (PomodoroSessionRecord record) =>
              record.phase == TimerPhase.pomodoro &&
              keys.contains(_keyForTimestamp(record.completedAt)),
        )
        .fold<int>(
          0,
          (int sum, PomodoroSessionRecord r) => sum + r.durationMinutes,
        );
  }

  /// Consecutive logical days with at least one completed pomodoro, ending
  /// today or — with a same-day grace period — yesterday when today's first
  /// pomodoro has not been completed yet. Returns 0 when nothing recent.
  int currentStreak({DateTime? now}) {
    final Set<String> activeDays = _records
        .where((PomodoroSessionRecord r) => r.phase == TimerPhase.pomodoro)
        .map((PomodoroSessionRecord r) => _keyForTimestamp(r.completedAt))
        .toSet();
    if (activeDays.isEmpty) {
      return 0;
    }
    final DateTime today = _logicalDate(now ?? DateTime.now());
    final DateTime yesterday = DateTime(today.year, today.month, today.day - 1);
    DateTime cursor;
    if (activeDays.contains(_keyForDate(today))) {
      cursor = today;
    } else if (activeDays.contains(_keyForDate(yesterday))) {
      cursor = yesterday;
    } else {
      return 0;
    }
    int streak = 0;
    while (activeDays.contains(_keyForDate(cursor))) {
      streak += 1;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return streak;
  }

  /// Average focus minutes per logical day across the last [days] days.
  int dailyAverageMinutesInLastDays(int days, {DateTime? now}) {
    if (days <= 0) {
      return 0;
    }
    return (focusMinutesInLastDays(days, now: now) / days).round();
  }

  /// Focus minutes from pomodoro sessions in the last [days] logical days
  /// (today inclusive). Ordered oldest-to-newest.
  List<MapEntry<DateTime, int>> dailyFocusMinutesSeries(
    int days, {
    DateTime? now,
  }) {
    return <MapEntry<DateTime, int>>[
      for (final DateTime date in _recentLogicalDates(days, now))
        MapEntry<DateTime, int>(
          date,
          _focusMinutes(_pomodorosOnKey(_keyForDate(date))),
        ),
    ];
  }

  /// GitHub-style focus activity grid: exactly `weeks * 7` logical-day
  /// cells ordered oldest -> newest, ending on the logical day that
  /// contains [now]. Pomodoro sessions only; breaks never count.
  List<DailyFocusCell> focusHeatmapCells({int weeks = 12, DateTime? now}) {
    if (weeks <= 0) {
      return const <DailyFocusCell>[];
    }
    final DateTime base = _logicalDate(now ?? DateTime.now());
    final int total = weeks * 7;
    return <DailyFocusCell>[
      for (int i = total - 1; i >= 0; i--) () {
        final DateTime date = DateTime(base.year, base.month, base.day - i);
        final String key = _keyForDate(date);
        final Iterable<PomodoroSessionRecord> sessions = _pomodorosOnKey(key);
        return DailyFocusCell(
          logicalDate: date,
          dayKey: key,
          minutes: _focusMinutes(sessions),
          pomodoros: sessions.length,
        );
      }(),
    ];
  }

  /// Focus breakdown of pomodoro sessions within the last [days] logical
  /// days (same window rule as [dailyAverageMinutesInLastDays]: Today = 1,
  /// 7 Days = 7, 30 Days = 30). Groups by `categoryId ?? 'uncategorized'`,
  /// sorts descending by minutes (tie-break ascending by categoryId), and
  /// computes each category's share of the window total.
  List<CategoryFocusSummary> categoryBreakdownInLastDays(
    int days, {
    DateTime? now,
  }) {
    if (days <= 0) {
      return const <CategoryFocusSummary>[];
    }
    final Set<String> keys = _dayKeys(days, now);
    final Map<String, List<PomodoroSessionRecord>> grouped =
        <String, List<PomodoroSessionRecord>>{};
    for (final PomodoroSessionRecord record in _records) {
      if (record.phase != TimerPhase.pomodoro) {
        continue;
      }
      if (!keys.contains(_keyForTimestamp(record.completedAt))) {
        continue;
      }
      grouped
          .putIfAbsent(
            record.categoryId ?? 'uncategorized',
            () => <PomodoroSessionRecord>[],
          )
          .add(record);
    }
    final int totalMinutes = grouped.values.fold<int>(
      0,
      (int sum, List<PomodoroSessionRecord> records) =>
          sum + _focusMinutes(records),
    );
    return <CategoryFocusSummary>[
      for (final MapEntry<String, List<PomodoroSessionRecord>> entry
          in grouped.entries)
        CategoryFocusSummary(
          categoryId: entry.key,
          minutes: _focusMinutes(entry.value),
          pomodoros: entry.value.length,
          share: totalMinutes > 0
              ? _focusMinutes(entry.value) / totalMinutes
              : 0.0,
        ),
    ]..sort((CategoryFocusSummary a, CategoryFocusSummary b) {
        final int byMinutes = b.minutes.compareTo(a.minutes);
        return byMinutes != 0
            ? byMinutes
            : a.categoryId.compareTo(b.categoryId);
      });
  }

  /// Serialises all records as CSV with RFC 4180 escaping.
  String toCsv() {
    final StringBuffer buffer = StringBuffer();
    buffer.writeln(
      'id,completed_at,phase,duration_minutes,category,task_title,note',
    );
    for (final PomodoroSessionRecord record in _records) {
      buffer.writeln(
        '${record.id},${record.completedAt.toIso8601String()},'
        '${record.phase.name},${record.durationMinutes},'
        '${_csvField(record.categoryId)},'
        '${_csvField(record.taskTitle)},'
        '${_csvField(record.note)}',
      );
    }
    return buffer.toString();
  }

  /// RFC 4180 field escaping: null becomes an empty cell; values containing
  /// a comma, double quote, CR, or LF are wrapped in double quotes with
  /// internal quotes doubled.
  String _csvField(String? value) {
    if (value == null || value.isEmpty) {
      return '';
    }
    final bool needsQuotes =
        value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuotes) {
      return value;
    }
    return '"${value.replaceAll('"', '""')}"';
  }

  /// Removes every recorded session.
  void clearHistory() {
    _records.clear();
    _persist();
    notifyListeners();
  }

  void _persist() {
    unawaited(_storage?.saveStats(_records));
  }

  Iterable<PomodoroSessionRecord> _pomodorosOnKey(String key) {
    return _records.where(
      (PomodoroSessionRecord record) =>
          record.phase == TimerPhase.pomodoro &&
          _keyForTimestamp(record.completedAt) == key,
    );
  }

  int _focusMinutes(Iterable<PomodoroSessionRecord> records) {
    return records.fold<int>(
      0,
      (int sum, PomodoroSessionRecord r) => sum + r.durationMinutes,
    );
  }

  Set<String> _dayKeys(int days, DateTime? now) {
    return <String>{
      for (final DateTime date in _recentLogicalDates(days, now))
        _keyForDate(date),
    };
  }

  /// Calendar dates of the last [days] logical days, oldest first.
  List<DateTime> _recentLogicalDates(int days, DateTime? now) {
    final DateTime base = _logicalDate(now ?? DateTime.now());
    return <DateTime>[
      for (int i = days - 1; i >= 0; i--)
        DateTime(base.year, base.month, base.day - i),
    ];
  }

  /// Calendar date of the logical day that contains [timestamp].
  DateTime _logicalDate(DateTime timestamp) {
    final DateTime shifted = timestamp.subtract(Duration(hours: _dayStartHour));
    return DateTime(shifted.year, shifted.month, shifted.day);
  }

  /// Bucket key of the logical day that contains the real instant [timestamp].
  String _keyForTimestamp(DateTime timestamp) =>
      logicalDayKey(timestamp, _dayStartHour);

  /// Bucket key of the logical day labelled by the date-only value [date].
  ///
  /// Went through the same rule as [_keyForTimestamp] so labels and records
  /// can never disagree; a date-only value must not be shifted twice.
  String _keyForDate(DateTime date) => _keyForTimestamp(
    DateTime(date.year, date.month, date.day, _dayStartHour),
  );

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
