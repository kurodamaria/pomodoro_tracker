import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_tracker/models/task_models.dart';
import 'package:pomodoro_tracker/state/task_controller.dart';
import 'package:pomodoro_tracker/state/timer_controller.dart';
import 'package:pomodoro_tracker/theme/app_theme.dart';
import 'package:pomodoro_tracker/widgets/mini_timer_view.dart';
import 'package:pomodoro_tracker/widgets/todo_section.dart';

/// P4 visual evidence: renders the right-click context menu and the
/// 300x180 mini-mode surface to golden PNGs so the palette and layout
/// changes are reviewable without a live desktop session.
///
/// Regenerate with: `flutter test test/p4_visual_test.dart --update-goldens`
void main() {
  testWidgets('golden: task row context menu', (WidgetTester tester) async {
    final TaskController taskController = TaskController();
    await taskController.replaceTasks(<PomodoroTask>[
      PomodoroTask(
        id: 't1',
        title: '科研',
        bucket: TaskBucket.today,
        categoryId: FocusCategory.personal.id,
        createdAt: DateTime(2026, 12, 31),
      ),
    ]);
    final TimerController timerController = TimerController();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: TodoSection(
            taskController: taskController,
            timerController: timerController,
            categories: const <FocusCategory>[FocusCategory.personal],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byIcon(Icons.drag_handle),
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
    expect(find.text('Mark as done'), findsOneWidget);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/p4_context_menu.png'),
    );
  });

  testWidgets('golden: mini mode at 300x180', (WidgetTester tester) async {
    // Matches the 300x180 mini window client area.
    tester.view.physicalSize = const Size(300, 180);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final TimerController controller = TimerController()
      ..setActiveTaskTitle('科研')
      ..start();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MiniTimerView(
          controller: controller,
          isPinned: true,
          onTogglePin: () {},
          onExpand: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('25 : 00'), findsOneWidget);
    expect(find.text('科研'), findsOneWidget);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/p4_mini_mode.png'),
    );

    // The running controller owns a periodic ticker; stop it so the test
    // binding does not fail the pending-timer invariant at teardown.
    controller.stop();
  });
}