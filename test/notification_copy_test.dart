import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_tracker/services/notification_copy.dart';

void main() {
  group('notification copy', () {
    test('pomodoro with active task echoes the ellipsized title', () {
      final NotificationCopy copy =
          pomodoroCompletedCopy(taskTitle: '科研');
      expect(copy.title, 'Focus logged');
      expect(copy.body, '"科研" banked — take a well-earned break.');
    });

    test('pomodoro without a task uses the generic body', () {
      for (final String? title in <String?>[null, '']) {
        final NotificationCopy copy = pomodoroCompletedCopy(taskTitle: title);
        expect(copy.title, 'Focus logged');
        expect(copy.body, 'Session banked — take a well-earned break.');
      }
    });

    test('all tasks complete copy', () {
      final NotificationCopy copy = allTasksCompletedCopy();
      expect(copy.title, 'All tasks complete!');
      expect(copy.body, 'Every task banked. Take a well-earned break.');
    });

    test('break over copy', () {
      final NotificationCopy copy = breakCompletedCopy();
      expect(copy.title, 'Break over');
      expect(copy.body, 'Ready when you are — next focus block.');
    });

    test('one minute left copy', () {
      final NotificationCopy copy = oneMinuteLeftCopy();
      expect(copy.title, 'One minute left');
      expect(copy.body, 'Wrap up — the bell is close.');
    });

    test('ellipsizedTaskTitle trims past 32 chars with an ellipsis', () {
      final String exact = 'a' * 32;
      expect(ellipsizedTaskTitle(exact), exact);
      expect(ellipsizedTaskTitle('a' * 33), '${'a' * 32}…');

      final NotificationCopy copy =
          pomodoroCompletedCopy(taskTitle: 'b' * 40);
      expect(copy.body, '"${'b' * 32}…" banked — take a well-earned break.');
    });
  });
}