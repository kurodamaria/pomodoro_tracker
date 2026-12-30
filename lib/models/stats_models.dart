import 'timer_models.dart';

/// Safely resolves a [TimerPhase] from its serialized [name].
TimerPhase _timerPhaseFromName(String? name) {
  for (final TimerPhase value in TimerPhase.values) {
    if (value.name == name) {
      return value;
    }
  }
  return TimerPhase.pomodoro;
}

/// A single, locally recorded focus interval.
///
/// These records power the local statistics screen and are never uploaded
/// anywhere: there is no login, sync, or remote leaderboard.
class PomodoroSessionRecord {
  const PomodoroSessionRecord({
    required this.id,
    required this.completedAt,
    required this.durationMinutes,
    required this.phase,
    this.taskId,
    this.taskTitle,
    this.categoryId,
    this.note,
  });

  final String id;
  final DateTime completedAt;
  final int durationMinutes;
  final TimerPhase phase;

  /// The task this session was tracked against, if any.
  final String? taskId;
  final String? taskTitle;

  /// Id of the [FocusCategory] the task carried when the session completed.
  final String? categoryId;

  /// Optional reflection note captured after the session (Step 7b).
  final String? note;

  PomodoroSessionRecord copyWith({
    String? id,
    DateTime? completedAt,
    int? durationMinutes,
    TimerPhase? phase,
    String? taskId,
    String? taskTitle,
    String? categoryId,
    String? note,
    bool clearNote = false,
  }) {
    return PomodoroSessionRecord(
      id: id ?? this.id,
      completedAt: completedAt ?? this.completedAt,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      phase: phase ?? this.phase,
      taskId: taskId ?? this.taskId,
      taskTitle: taskTitle ?? this.taskTitle,
      categoryId: categoryId ?? this.categoryId,
      note: clearNote ? null : (note ?? this.note),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'completedAt': completedAt.toIso8601String(),
        'durationMinutes': durationMinutes,
        'phase': phase.name,
        'taskId': taskId,
        'taskTitle': taskTitle,
        'categoryId': categoryId,
        if (note != null) 'note': note,
      };

  factory PomodoroSessionRecord.fromJson(Map<String, dynamic> json) {
    // A missing, null, or whitespace-only note all normalize to null.
    final String? rawNote = (json['note'] as String?)?.trim();
    return PomodoroSessionRecord(
      id: json['id'] as String? ?? '',
      completedAt: DateTime.tryParse(json['completedAt'] as String? ?? '') ??
          DateTime.now(),
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
      phase: _timerPhaseFromName(json['phase'] as String?),
      taskId: json['taskId'] as String?,
      taskTitle: json['taskTitle'] as String?,
      // Legacy files stored the closed enum under 'category'.
      categoryId: (json['categoryId'] ?? json['category']) as String?,
      note: (rawNote == null || rawNote.isEmpty) ? null : rawNote,
    );
  }
}
