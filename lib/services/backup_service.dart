import 'dart:convert';

import '../models/stats_models.dart';
import '../models/task_models.dart';
import '../models/timer_models.dart';

/// Thrown when backup JSON fails syntax or schema validation.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);

  /// Human-readable, user-facing explanation of the failure.
  final String message;

  @override
  String toString() => 'BackupFormatException: $message';
}

/// An immutable, versioned snapshot of every piece of user data the app
/// owns: settings, tasks, and session history.
class BackupPayload {
  const BackupPayload({
    required this.schemaVersion,
    required this.exportedAt,
    required this.settings,
    required this.tasks,
    required this.sessions,
  });

  final int schemaVersion;
  final DateTime exportedAt;
  final TimerSettings settings;
  final List<PomodoroTask> tasks;
  final List<PomodoroSessionRecord> sessions;
}

/// Encodes and decodes the app's local-first JSON backup format.
///
/// The codec is pure Dart: no platform channels, no new dependencies, and
/// identical behavior on every Flutter target. Device-local state such as
/// `onboardingSeen` is intentionally excluded so a backup never re-hides
/// the first-run guide on a restored machine.
class BackupService {
  const BackupService._();

  /// The schema version this build writes and accepts.
  static const int currentSchemaVersion = 1;

  /// Pretty-prints the full backup document for [settings], [tasks], and
  /// [sessions]. [exportedAt] defaults to now (UTC).
  static String encode({
    required TimerSettings settings,
    required List<PomodoroTask> tasks,
    required List<PomodoroSessionRecord> sessions,
    DateTime? exportedAt,
  }) {
    final Map<String, dynamic> document = <String, dynamic>{
      'schemaVersion': currentSchemaVersion,
      'app': 'pomodoro_tracker',
      'exportedAt': (exportedAt ?? DateTime.now()).toUtc().toIso8601String(),
      'settings': settings.toJson(),
      'tasks': tasks
          .map((PomodoroTask task) => task.toJson())
          .toList(),
      'sessions': sessions
          .map((PomodoroSessionRecord record) => record.toJson())
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(document);
  }

  /// Parses and validates [rawJson], throwing [BackupFormatException] with a
  /// clear message on any failure. Delegates field parsing to the existing
  /// model `fromJson` factories so legacy fields migrate cleanly.
  static BackupPayload decode(String rawJson) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } catch (_) {
      throw const BackupFormatException('Backup JSON is not valid JSON.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const BackupFormatException(
        'Backup JSON root must be an object.',
      );
    }
    final Object? schemaVersion = decoded['schemaVersion'];
    if (schemaVersion != currentSchemaVersion) {
      throw BackupFormatException(
        'Unsupported backup schemaVersion "$schemaVersion"; '
        'expected $currentSchemaVersion.',
      );
    }
    final Object? settingsJson = decoded['settings'];
    if (settingsJson is! Map<String, dynamic>) {
      throw const BackupFormatException(
        'Backup "settings" must be an object.',
      );
    }
    final Object? tasksJson = decoded['tasks'];
    if (tasksJson is! List ||
        tasksJson.any((Object? entry) => entry is! Map<String, dynamic>)) {
      throw const BackupFormatException(
        'Backup "tasks" must be a list of objects.',
      );
    }
    final Object? sessionsJson = decoded['sessions'];
    if (sessionsJson is! List ||
        sessionsJson.any((Object? entry) => entry is! Map<String, dynamic>)) {
      throw const BackupFormatException(
        'Backup "sessions" must be a list of objects.',
      );
    }

    final TimerSettings settings;
    final List<PomodoroTask> tasks;
    final List<PomodoroSessionRecord> sessions;
    try {
      settings = TimerSettings.fromJson(settingsJson);
      tasks = tasksJson
          .cast<Map<String, dynamic>>()
          .map(PomodoroTask.fromJson)
          .toList();
      sessions = sessionsJson
          .cast<Map<String, dynamic>>()
          .map(PomodoroSessionRecord.fromJson)
          .toList();
    } catch (error) {
      throw BackupFormatException(
        'Backup payload failed validation: $error',
      );
    }

    return BackupPayload(
      schemaVersion: currentSchemaVersion,
      exportedAt:
          DateTime.tryParse(decoded['exportedAt'] as String? ?? '') ??
          DateTime.now(),
      settings: settings,
      tasks: tasks,
      sessions: sessions,
    );
  }
}