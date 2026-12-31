import 'dart:typed_data';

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

/// The committed goldens are rasterized on the dev machine; GitHub CI
/// runners can render slightly different anti-aliasing (different CPU
/// SIMD paths inside Skia), producing AA-level diffs of a few thousand
/// pixels. This comparator keeps the framework's compare-and-report flow
/// but allows a small pixel budget; real regressions (wrong palette,
/// layout shifts) still fail.
class _TolerantGoldenFileComparator extends LocalFileComparator {
  _TolerantGoldenFileComparator(super.testFile);

  /// Fraction of total pixels allowed to differ (0.002 = 0.2%).
  /// Observed cross-machine AA noise is ~0.03%; real regressions move
  /// thousands of times more pixels.
  static const double maxDiffPercent = 0.002;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final ComparisonResult result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (result.passed || result.diffPercent <= maxDiffPercent) {
      result.dispose();
      return true;
    }
    final String error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }
}

void main() {
  // `flutter test` installs a zero-tolerance LocalFileComparator before
  // main() runs; swap in the tolerant one for these goldens.
  goldenFileComparator = _TolerantGoldenFileComparator(
    Uri.parse('test/p4_visual_test.dart'),
  );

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