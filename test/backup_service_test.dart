import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:pomodoro_tracker/models/stats_models.dart';
import 'package:pomodoro_tracker/models/task_models.dart';
import 'package:pomodoro_tracker/models/timer_models.dart';
import 'package:pomodoro_tracker/services/backup_service.dart';

void main() {
  const FocusCategory deep = FocusCategory(
    id: 'deep',
    name: 'deep work',
    colorValue: 0xFF7C3AED,
  );

  final TimerSettings settings = const TimerSettings().copyWith(
    playAmbientNoise: true,
    ambientVolume: 0.4,
    categories: <FocusCategory>[deep],
  );

  final PomodoroTask task = PomodoroTask(
    id: 't1',
    title: 'Ship the backup codec',
    bucket: TaskBucket.today,
    categoryId: 'deep',
    createdAt: DateTime(2026, 12, 1),
  );

  final PomodoroSessionRecord session = PomodoroSessionRecord(
    id: 's1',
    completedAt: DateTime(2026, 12, 30, 12),
    durationMinutes: 25,
    phase: TimerPhase.pomodoro,
    taskTitle: 'Ship the backup codec',
    note: 'flowed well',
  );

  Map<String, dynamic> validDoc() => <String, dynamic>{
    'schemaVersion': 1,
    'app': 'pomodoro_tracker',
    'exportedAt': '2026-12-30T00:00:00.000Z',
    'settings': const TimerSettings().toJson(),
    'tasks': <Object>[],
    'sessions': <Object>[],
  };

  group('BackupService round-trip', () {
    test('encode -> decode preserves categories, ambience, tasks, and notes',
        () {
      final String json = BackupService.encode(
        settings: settings,
        tasks: <PomodoroTask>[task],
        sessions: <PomodoroSessionRecord>[session],
        exportedAt: DateTime.utc(2026, 12, 30),
      );

      final Map<String, dynamic> doc =
          jsonDecode(json) as Map<String, dynamic>;
      expect(doc['schemaVersion'], 1);
      expect(doc['app'], 'pomodoro_tracker');
      expect(doc.containsKey('onboardingSeen'), isFalse);
      expect(DateTime.parse(doc['exportedAt'] as String).toUtc(),
          DateTime.utc(2026, 12, 30));

      final BackupPayload payload = BackupService.decode(json);
      expect(payload.schemaVersion, 1);
      expect(payload.settings.categories, <FocusCategory>[deep]);
      expect(payload.settings.playAmbientNoise, isTrue);
      expect(payload.settings.ambientVolume, 0.4);
      expect(payload.tasks.single.id, 't1');
      expect(payload.tasks.single.title, 'Ship the backup codec');
      expect(payload.tasks.single.categoryId, 'deep');
      expect(payload.sessions.single.id, 's1');
      expect(payload.sessions.single.taskTitle, 'Ship the backup codec');
      expect(payload.sessions.single.note, 'flowed well');
    });

    test('encoded JSON is pretty-printed', () {
      final String json = BackupService.encode(
        settings: settings,
        tasks: const <PomodoroTask>[],
        sessions: const <PomodoroSessionRecord>[],
      );
      expect(json, contains('\n  '));
    });
  });

  group('BackupService.decode rejection', () {
    test('rejects malformed JSON', () {
      expect(
        () => BackupService.decode('not json'),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('rejects non-object root', () {
      expect(
        () => BackupService.decode('[1, 2]'),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('rejects unsupported schemaVersion', () {
      final Map<String, dynamic> doc = validDoc()
        ..['schemaVersion'] = 99;
      expect(
        () => BackupService.decode(jsonEncode(doc)),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('rejects wrong-typed settings, tasks, and sessions', () {
      expect(
        () => BackupService.decode(
          jsonEncode(validDoc()..['settings'] = <Object>[]),
        ),
        throwsA(isA<BackupFormatException>()),
      );
      expect(
        () => BackupService.decode(
          jsonEncode(validDoc()..['tasks'] = <String, Object>{'a': 1}),
        ),
        throwsA(isA<BackupFormatException>()),
      );
      expect(
        () => BackupService.decode(
          jsonEncode(validDoc()..['sessions'] = 'nope'),
        ),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('rejection messages are user-facing and non-empty', () {
      try {
        BackupService.decode('not json');
        fail('expected BackupFormatException');
      } on BackupFormatException catch (error) {
        expect(error.message, isNotEmpty);
        expect(error.toString(), contains('BackupFormatException'));
      }
    });
  });
}