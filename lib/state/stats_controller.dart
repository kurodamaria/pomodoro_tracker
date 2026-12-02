import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/stats_models.dart';
import '../models/task_models.dart';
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
        List<PomodoroSessionRecord>.from(_records)
          ..sort((PomodoroSessionRecord a, PomodoroSessionRecord b) =>
              b.completedAt.compareTo(a.completedAt));
    return List<PomodoroSessionRecord>.unmodifiable(sorted);
  }

  /// Appends a completed session and notifies listeners.
  void recordSession({
    required TimerPhase phase,
    required int durationMinutes,
    String? taskId,
    String? taskTitle,
    TaskCategory? category,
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
        category: category,
      ),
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
        .where((PomodoroSessionRecord record) =>
            record.phase == TimerPhase.pomodoro &&
            keys.contains(_keyForTimestamp(record.completedAt)))
        .length;
  }

  /// Focus minutes in the last [days] logical days (today inclusive).
  int focusMinutesInLastDays(int days, {DateTime? now}) {
    final Set<String> keys = _dayKeys(days, now);
    return _records
        .where((PomodoroSessionRecord record) =>
            record.phase == TimerPhase.pomodoro &&
            keys.contains(_keyForTimestamp(record.completedAt)))
        .fold<int>(0, (int sum, PomodoroSessionRecord r) =>
            sum + r.durationMinutes);
  }

  /// A per-day pomodoro count series, oldest first, spanning [days] days.
  List<MapEntry<DateTime, int>> dailyPomodorosSeries(
    int days, {
    DateTime? now,
  }) {
    return <MapEntry<DateTime, int>>[
      for (final DateTime date in _recentLogicalDates(days, now))
        MapEntry<DateTime, int>(
          date,
          _pomodorosOnKey(_keyForDate(date)).length,
        ),
    ];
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

  /// Pomodoro counts grouped by [TaskCategory] over the last [days] days.
  Map<TaskCategory, int> categoryBreakdown(int days, {DateTime? now}) {
    final Set<String> keys = _dayKeys(days, now);
    final Map<TaskCategory, int> result = <TaskCategory, int>{};
    for (final PomodoroSessionRecord record in _records) {
      if (record.phase != TimerPhase.pomodoro) {
        continue;
      }
      if (record.category == null) {
        continue;
      }
      if (!keys.contains(_keyForTimestamp(record.completedAt))) {
        continue;
      }
      final TaskCategory category = record.category!;
      result[category] = (result[category] ?? 0) + 1;
    }
    return result;
  }

  /// Serialises all records as CSV with quote-escaped task titles.
  String toCsv() {
    final StringBuffer buffer = StringBuffer();
    buffer.writeln('id,completed_at,phase,duration_minutes,category,task_title');
    for (final PomodoroSessionRecord record in _records) {
      final String title = record.taskTitle == null
          ? ''
          : '"${record.taskTitle!.replaceAll('"', '""')}"';
      buffer.writeln(
        '${record.id},${record.completedAt.toIso8601String()},'
        '${record.phase.name},${record.durationMinutes},'
        '${record.category?.name ?? ''},$title',
      );
    }
    return buffer.toString();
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
    return _records.where((PomodoroSessionRecord record) =>
        record.phase == TimerPhase.pomodoro &&
        _keyForTimestamp(record.completedAt) == key);
  }

  int _focusMinutes(Iterable<PomodoroSessionRecord> records) {
    return records.fold<int>(0,
        (int sum, PomodoroSessionRecord r) => sum + r.durationMinutes);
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
    final DateTime shifted =
        timestamp.subtract(Duration(hours: _dayStartHour));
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
      DateTime(date.year, date.month, date.day, _dayStartHour));

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
