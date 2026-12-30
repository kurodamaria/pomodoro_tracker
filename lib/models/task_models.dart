/// Local-only task domain models.
library;

/// The scheduling bucket a task lives in.
enum TaskBucket { today, inbox, tomorrow, week, later }

/// A user-extensible focus category (tag) used to group local tasks.
///
/// Categories are configured in the local settings and persisted on-device;
/// nothing about them depends on a network or account.
class FocusCategory {
  const FocusCategory({
    required this.id,
    required this.name,
    required this.colorValue,
  });

  /// The built-in category every fresh install starts with.
  static const FocusCategory personal = FocusCategory(
    id: 'personal',
    name: 'personal',
    colorValue: 0xFF4C9195,
  );

  /// The second built-in category, kept for backwards compatibility.
  static const FocusCategory work = FocusCategory(
    id: 'work',
    name: 'work',
    colorValue: 0xFF457CA3,
  );

  /// The factory category list, used when none are configured.
  static const List<FocusCategory> defaults = <FocusCategory>[
    personal,
    work,
  ];

  /// Swatch colors offered when creating a custom category.
  static const List<int> palette = <int>[
    0xFF4C9195,
    0xFF457CA3,
    0xFFC94A4A,
    0xFF6B8E23,
    0xFFD97706,
    0xFF7C3AED,
  ];

  final String id;
  final String name;

  /// ARGB color rendered on task badges and filter chips.
  final int colorValue;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'colorValue': colorValue,
      };

  factory FocusCategory.fromJson(Map<String, dynamic> json) {
    return FocusCategory(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      colorValue: (json['colorValue'] as num?)?.toInt() ?? personal.colorValue,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is FocusCategory &&
        other.id == id &&
        other.name == name &&
        other.colorValue == colorValue;
  }

  @override
  int get hashCode => Object.hash(id, name, colorValue);
}

/// Safely resolves a [TaskBucket] from its serialized [name].
TaskBucket _taskBucketFromName(String? name) {
  for (final TaskBucket value in TaskBucket.values) {
    if (value.name == name) {
      return value;
    }
  }
  return TaskBucket.today;
}

/// An immutable, local TODO item tracked against pomodoro estimates.
class PomodoroTask {
  const PomodoroTask({
    required this.id,
    required this.title,
    required this.bucket,
    required this.categoryId,
    this.estimatedPomodoros = 1,
    this.completedPomodoros = 0,
    this.isCompleted = false,
    required this.createdAt,
  })  : assert(estimatedPomodoros >= 1),
        assert(completedPomodoros >= 0);

  final String id;
  final String title;
  final TaskBucket bucket;

  /// Id of the [FocusCategory] this task is tagged with.
  final String categoryId;

  /// Always at least `1`.
  final int estimatedPomodoros;

  /// Always at least `0`.
  final int completedPomodoros;

  final bool isCompleted;
  final DateTime createdAt;

  PomodoroTask copyWith({
    String? id,
    String? title,
    TaskBucket? bucket,
    String? categoryId,
    int? estimatedPomodoros,
    int? completedPomodoros,
    bool? isCompleted,
    DateTime? createdAt,
  }) {
    return PomodoroTask(
      id: id ?? this.id,
      title: title ?? this.title,
      bucket: bucket ?? this.bucket,
      categoryId: categoryId ?? this.categoryId,
      estimatedPomodoros: estimatedPomodoros ?? this.estimatedPomodoros,
      completedPomodoros: completedPomodoros ?? this.completedPomodoros,
      isCompleted: isCompleted ?? this.isCompleted,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'bucket': bucket.name,
        'categoryId': categoryId,
        'estimatedPomodoros': estimatedPomodoros,
        'completedPomodoros': completedPomodoros,
        'isCompleted': isCompleted,
        'createdAt': createdAt.toIso8601String(),
      };

  factory PomodoroTask.fromJson(Map<String, dynamic> json) {
    return PomodoroTask(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      bucket: _taskBucketFromName(json['bucket'] as String?),
      // Legacy files stored the closed enum under 'category'; both spellings
      // resolve to the same open-ended id.
      categoryId:
          (json['categoryId'] ?? json['category']) as String? ??
              FocusCategory.personal.id,
      estimatedPomodoros:
          ((json['estimatedPomodoros'] as num?)?.toInt() ?? 1).clamp(1, 1000000),
      completedPomodoros:
          ((json['completedPomodoros'] as num?)?.toInt() ?? 0).clamp(0, 1000000),
      isCompleted: json['isCompleted'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
