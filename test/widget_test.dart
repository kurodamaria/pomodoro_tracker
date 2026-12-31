// Smoke tests for the Pomodoro Tracker app shell, navigation, and timer card.

// The legacy tray_manager MenuItem API is deprecated in favour of the native
// one, but TrayService.buildMenuItems exposes the legacy type (matching
// lib/services/tray_service.dart, which ignores the same lint file-wide).
// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show LogicalKeyboardKey, MethodCall, SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pomodoro_tracker/main.dart';
import 'package:pomodoro_tracker/models/stats_models.dart';
import 'package:pomodoro_tracker/models/task_models.dart';
import 'package:pomodoro_tracker/models/timer_models.dart';
import 'package:pomodoro_tracker/screens/stats_screen.dart';
import 'package:pomodoro_tracker/services/backup_service.dart';
import 'package:pomodoro_tracker/services/desktop_notification_service.dart';
import 'package:pomodoro_tracker/services/desktop_window_service.dart';
import 'package:pomodoro_tracker/services/local_storage_service.dart';
import 'package:pomodoro_tracker/services/sound_service.dart';
import 'package:pomodoro_tracker/services/tray_service.dart';
import 'package:pomodoro_tracker/state/stats_controller.dart';
import 'package:pomodoro_tracker/state/task_controller.dart';
import 'package:pomodoro_tracker/state/timer_controller.dart';
import 'package:pomodoro_tracker/theme/app_theme.dart';
import 'package:tray_manager/legacy.dart' show MenuItem;
import 'package:pomodoro_tracker/widgets/mini_timer_view.dart';
import 'package:pomodoro_tracker/widgets/pressable_scale.dart';
import 'package:pomodoro_tracker/widgets/scheduler_dialog.dart';
import 'package:pomodoro_tracker/widgets/timer_card.dart';
import 'package:pomodoro_tracker/widgets/timer_ring_painter.dart';
import 'package:pomodoro_tracker/widgets/todo_section.dart';

/// A [SoundService] that records ambient-noise lifecycle calls instead of
/// touching the platform audio channel, so widget tests can assert that the
/// brown-noise ambience follows the timer run state.
class _SpySoundService extends SoundService {
  _SpySoundService() : super(enabled: false);

  final List<String> events = <String>[];

  @override
  Future<void> startAmbientNoise({required double volume}) async {
    events.add('start');
  }

  @override
  Future<void> setAmbientVolume(double volume) async {
    events.add('volume');
  }

  @override
  Future<void> stopAmbientNoise() async {
    events.add('stop');
  }

  @override
  Future<void> playFocusComplete(double volume) async {
    events.add('focusChime');
  }

  @override
  Future<void> playBreakOver(double volume) async {
    events.add('breakChime');
  }
}

void main() {
  setUp(() {
    // The first-run guide is modal, so every test starts as if the guide was
    // already dismissed; guide-specific tests re-seed an empty store.
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocalStorageService.onboardingSeenKey: true,
    });
  });

  testWidgets('App shell renders and navigation switches views', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );

    // The app bar title is always visible.
    expect(find.text('Pomodoro Tracker'), findsOneWidget);

    // The timer card is the default view.
    expect(find.text('START'), findsOneWidget);

    // The hairline progress bar is hidden while idle...
    expect(
      find.byKey(const ValueKey<String>('timer_card_progress')),
      findsNothing,
    );

    // ...and appears once the timer starts.
    await tester.tap(find.text('START'));
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('timer_card_progress')),
      findsOneWidget,
    );

    // Switch to Stats.
    await tester.tap(find.widgetWithText(TextButton, 'Stats'));
    await tester.pump();
    expect(find.text('Stats'), findsWidgets);

    // Switch to Settings.
    await tester.tap(find.widgetWithText(TextButton, 'Settings'));
    await tester.pump();
    expect(find.text('Settings'), findsWidgets);
  });

  testWidgets('Timer card controls reflect the run state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );

    // Idle: START is available, STOP is disabled.
    expect(find.text('START'), findsOneWidget);
    expect(find.text('STOP'), findsOneWidget);
    expect(find.text('PAUSE'), findsNothing);
    expect(find.text('RESUME'), findsNothing);

    // Running: PAUSE and STOP are shown.
    await tester.tap(find.text('START'));
    await tester.pump();
    expect(find.text('PAUSE'), findsOneWidget);
    expect(find.text('STOP'), findsOneWidget);
    expect(find.text('START'), findsNothing);

    // Paused: RESUME and DONE are shown.
    await tester.tap(find.text('PAUSE'));
    await tester.pump();
    expect(find.text('RESUME'), findsOneWidget);
    expect(find.text('DONE'), findsOneWidget);
    expect(find.text('PAUSE'), findsNothing);
  });

  testWidgets('Adding a task shows it as the active task in the TimerCard', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );

    final Finder addButton = find.byIcon(Icons.add);
    await tester.ensureVisible(addButton);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Write report');
    await tester.tap(addButton);
    await tester.pump();

    expect(
      find.descendant(
        of: find.byType(TimerCard),
        matching: find.text('Write report'),
      ),
      findsOneWidget,
    );

    // The row shows this task's cumulative finish time next to its badge.
    final Finder taskRow = find
        .ancestor(
          of: find.byIcon(Icons.drag_handle),
          matching: find.byType(Row),
        )
        .first;
    expect(
      find.descendant(
        of: taskRow,
        matching: find.textContaining(RegExp(r'\d{1,2}:\d{2}')),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Selecting a scheme updates the timer countdown', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );

    // Open Settings.
    await tester.tap(find.widgetWithText(TextButton, 'Settings'));
    await tester.pumpAndSettle();

    // Choose the personal scheme (30/2/25/4).
    await tester.tap(find.text('personal · 30/2/25/4'));
    await tester.pumpAndSettle();

    // Back to the timer, which now reflects a 30 minute pomodoro.
    await tester.tap(find.widgetWithText(TextButton, 'Timer'));
    await tester.pumpAndSettle();
    expect(find.text('30 : 00'), findsOneWidget);
  });

  testWidgets('Stats screen shows the daily goal and empty state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );

    await tester.tap(find.widgetWithText(TextButton, 'Stats'));
    await tester.pumpAndSettle();

    expect(find.text("Today's Goal"), findsOneWidget);
    expect(
      find.text(
        'Finish a Pomodoro and your focus history lands here.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Renders without overflow at a 260px wide viewport', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(260, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('25 : 00'), findsOneWidget);
    expect(find.text('START'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Session notes edit from Recent Sessions at 260px', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocalStorageService.onboardingSeenKey: true,
      LocalStorageService.statsKey:
          '[{"id":"seed-1","completedAt":"2026-03-10T09:00:00.000",'
          '"durationMinutes":25,"phase":"pomodoro",'
          '"taskTitle":"Seed task","categoryId":"work"}]',
    });
    tester.view.physicalSize = const Size(260, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );
    await tester.pumpAndSettle();

    // At 260px the app bar switches to icon navigation.
    await tester.tap(find.byTooltip('Stats'));
    await tester.pumpAndSettle();

    expect(find.text('Recent Sessions'), findsOneWidget);

    // The seeded session starts without a note; the action reads "Add note".
    final Finder editNote = find.byKey(const Key('edit_note_seed-1'));
    await tester.ensureVisible(editNote);
    await tester.tap(editNote);
    await tester.pumpAndSettle();
    expect(find.text('Session Note'), findsOneWidget);
    expect(find.byTooltip('Add note'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('session_note_field')),
      'Deep work, zero blockers',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // The note renders under the session metadata...
    expect(find.text('Deep work, zero blockers'), findsOneWidget);
    // ...and the row's action flips to the edit-note icon.
    expect(find.byTooltip('Edit note'), findsOneWidget);

    // Zero overflow at a 260px-wide viewport.
    expect(tester.takeException(), isNull);

    // Clear restores the session: the note disappears and the action
    // flips back to the add-note affordance.
    await tester.tap(find.byTooltip('Edit note'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Clear'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Deep work, zero blockers'), findsNothing);
    expect(find.byTooltip('Add note'), findsOneWidget);

    // Zero overflow at desktop and phone widths as well.
    tester.view.physicalSize = const Size(1280, 720);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(360, 640);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Stats range control is scoped to the summary cards', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );

    await tester.tap(find.widgetWithText(TextButton, 'Stats'));
    await tester.pumpAndSettle();

    expect(find.text('Summary'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('7 Days'), findsOneWidget);
    expect(find.text('30 Days'), findsOneWidget);

    await tester.tap(find.text('30 Days'));
    await tester.pumpAndSettle();

    // The trend window never follows the selection, so its caption stays true.
    expect(find.text('Last 7 Days (Minutes)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Stats screen renders without overflow at a 260px viewport', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(260, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );

    // Below 480px the app bar nav collapses to icon buttons (main.dart:625).
    await tester.tap(find.byTooltip('Stats'));
    await tester.pumpAndSettle();

    expect(find.text("Today's Goal"), findsOneWidget);
    expect(find.text('Current Streak'), findsOneWidget);
    expect(find.text('Summary'), findsOneWidget);
    expect(find.text('Daily Avg'), findsOneWidget);
    expect(find.text('Last 7 Days (Minutes)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mini Mode toggles to MiniTimerView and back', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );

    expect(find.byType(TodoSection), findsOneWidget);

    await tester.tap(find.byIcon(Icons.picture_in_picture_alt_outlined));
    await tester.pumpAndSettle();

    expect(find.byType(MiniTimerView), findsOneWidget);
    expect(find.byType(TodoSection), findsNothing);

    await tester.tap(find.byIcon(Icons.open_in_full));
    await tester.pumpAndSettle();

    expect(find.byType(MiniTimerView), findsNothing);
    expect(find.byType(TodoSection), findsOneWidget);
  });

  testWidgets('Break phase offers SKIP instead of PAUSE', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );

    // Switching to Short Break leaves it idle with START + SKIP.
    await tester.tap(find.text('Short Break'));
    await tester.pumpAndSettle();
    expect(find.text('START'), findsOneWidget);
    expect(find.text('SKIP'), findsOneWidget);

    // Running a break shows SKIP + STOP, never PAUSE or RESUME.
    await tester.tap(find.text('START'));
    await tester.pump();
    expect(find.text('PAUSE'), findsNothing);
    expect(find.text('RESUME'), findsNothing);
    expect(find.text('SKIP'), findsOneWidget);
    expect(find.text('STOP'), findsOneWidget);

    // Skipping the break returns to an idle Pomodoro.
    await tester.tap(find.text('SKIP'));
    await tester.pumpAndSettle();
    expect(find.text('25 : 00'), findsOneWidget);
    expect(find.text('START'), findsOneWidget);
    expect(find.text('PAUSE'), findsNothing);
  });

  testWidgets('FINISH TIME is hidden while the TODO queue is empty', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );

    expect(find.textContaining('FINISH TIME'), findsNothing);

    final Finder addButton = find.byIcon(Icons.add);
    await tester.ensureVisible(addButton);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Write report');
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    expect(find.textContaining('FINISH TIME'), findsOneWidget);
  });

  testWidgets('Settings Application tab exposes the day start hour', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );

    await tester.tap(find.widgetWithText(TextButton, 'Settings'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(Tab, 'Application'));
    await tester.pumpAndSettle();

    expect(find.text('New day starts at'), findsOneWidget);
    expect(find.text('12:00 AM'), findsOneWidget);
    expect(
      find.text(
        'Sets when your daily count resets. Past stats regroup to match.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('SchedulerDialog files a task in a bucket and moves it back', (
    WidgetTester tester,
  ) async {
    final TaskController tasks = TaskController();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SchedulerDialog(
            taskController: tasks,
            categories: FocusCategory.defaults,
          ),
        ),
      ),
    );

    expect(find.text('Inbox'), findsOneWidget);
    expect(find.text('Tomorrow'), findsOneWidget);
    expect(find.text('Week'), findsOneWidget);
    expect(find.text('Later'), findsOneWidget);

    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(find.text('The list is empty'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Scheduled item');
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();

    expect(
      tasks.tasksForBucket(TaskBucket.week).single.title,
      'Scheduled item',
    );
    expect(find.text('Scheduled item'), findsOneWidget);

    await tester.tap(find.byTooltip('Move to Today'));
    await tester.pumpAndSettle();

    expect(tasks.tasksForBucket(TaskBucket.week), isEmpty);
    expect(tasks.activeTask?.title, 'Scheduled item');

    tasks.dispose();
  });

  testWidgets('Mini Mode celebration UI renders without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(300, 180);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: 280,
                maxWidth: 280,
                minHeight: 160,
                maxHeight: 160,
              ),
              child: MiniTimerView(
                controller: TimerController(
                  settings: TimerSettings(
                    pomodoroMinutes: 25,
                    shortBreakMinutes: 5,
                    longBreakMinutes: 15,
                    dailyGoal: 8,
                    clearDoneDaily: true,
                    playAlarmSound: true,
                    notifyOneMinuteLeft: false,
                    playTickingSound: false,
                  ),
                ),
                isPinned: true,
                onTogglePin: () {},
                onExpand: () {},
                showCelebration: true,
                onDismissCelebration: () {},
              ),
            );
          },
        ),
      ),
    );

    // Verify celebration UI elements are present
    expect(find.text('All tasks complete!'), findsOneWidget);
    expect(find.text('OK'), findsOneWidget);

    // Verify OK button is tappable
    await tester.tap(find.text('OK'));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'MiniTimerView renders an active task without overflow at 280x128',
    (WidgetTester tester) async {
      // 280x160 outer Windows window minus the 32px title bar.
      tester.view.physicalSize = const Size(280, 128);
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

      expect(find.text('25 : 00'), findsOneWidget);
      expect(find.text('科研'), findsOneWidget);
      expect(find.text('PAUSE'), findsOneWidget);

      // The hairline progress bar renders while running.
      expect(
        find.byKey(const ValueKey<String>('mini_timer_progress')),
        findsOneWidget,
      );

      // No RenderFlex overflow exceptions.
      expect(tester.takeException(), isNull);

      controller.dispose();
    },
  );

  testWidgets(
    'MiniTimerView shows remaining pomodoros and finish time at 280x128',
    (WidgetTester tester) async {
      // 280x160 outer Windows window minus the 32px title bar.
      tester.view.physicalSize = const Size(280, 128);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final TimerController controller = TimerController()..start();
      final TaskController taskController = TaskController()
        ..addTask(title: '工作', estimatedPomodoros: 4)
        ..recordCompletedPomodoroOnActiveTask();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MiniTimerView(
            controller: controller,
            taskController: taskController,
            isPinned: true,
            onTogglePin: () {},
            onExpand: () {},
          ),
        ),
      );

      expect(find.text('工作'), findsOneWidget);
      expect(find.textContaining('3 left'), findsOneWidget);
      // Formatted finish time (12h "h:mm AM/PM" or 24h "HH:mm"); the timer's
      // '25 : 00' has spaced colons so it cannot match this pattern.
      expect(find.textContaining(RegExp(r'\d{1,2}:\d{2}')), findsOneWidget);

      // No RenderFlex overflow exceptions.
      expect(tester.takeException(), isNull);

      controller.dispose();
      taskController.dispose();
    },
  );

  testWidgets('Adding a category in Settings updates the TODO filter chips', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );

    await tester.tap(find.widgetWithText(TextButton, 'Settings'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(Tab, 'Application'));
    await tester.pumpAndSettle();

    // The category input is identified by its hint, never by index, so the
    // test survives additions to the tab.
    final Finder categoryField = find.ancestor(
      of: find.text('New category'),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(categoryField);
    await tester.enterText(categoryField, 'research');
    // Settle before tapping: the tooltip's surrogate box is only repositioned
    // on the next frame, and a stale box makes the tap miss.
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add category'));
    await tester.pumpAndSettle();

    // The chip shows up in the Settings category list immediately.
    expect(find.text('research'), findsOneWidget);

    // And the TODO section filter chips pick the new category up too.
    await tester.tap(find.widgetWithText(TextButton, 'Timer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('research'), findsWidgets);

    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'desktop keyboard shortcuts work unguarded and are ignored while typing',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        PomodoroTrackerApp(
          soundService: SoundService(enabled: false),
          windowService: DesktopWindowService(enabled: false),
          trayService: TrayService(enabled: false),
          notificationService: DesktopNotificationService(enabled: false),
        ),
      );

      // Space starts the Pomodoro, Space again pauses, Escape stops.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(find.text('PAUSE'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(find.text('RESUME'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('START'), findsOneWidget);

      // M enters Mini Mode; M again returns to the app shell.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
      await tester.pump();
      expect(find.byType(MiniTimerView), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
      await tester.pump();
      expect(find.byType(MiniTimerView), findsNothing);

      // S skips from Pomodoro to Short Break.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.pump();
      expect(find.text('SHORT BREAK'), findsOneWidget);

      // While the TODO field holds focus the same keys are strict no-ops:
      // no start, no phase skip, no Mini Mode.
      await tester.enterText(find.byType(TextField).first, 'm s ');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.pump();

      expect(find.text('START'), findsOneWidget);
      expect(find.text('PAUSE'), findsNothing);
      expect(find.text('SHORT BREAK'), findsOneWidget);
      expect(find.byType(MiniTimerView), findsNothing);
    },
  );

  testWidgets('Settings Notifications tab previews the phase chimes', (
    WidgetTester tester,
  ) async {
    final _SpySoundService sound = _SpySoundService();

    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: sound,
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(TextButton, 'Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Notifications'));
    await tester.pumpAndSettle();

    final Finder focusChime = find.byKey(const Key('preview_focus_chime'));
    final Finder breakChime = find.byKey(const Key('preview_break_chime'));
    await tester.ensureVisible(focusChime);
    await tester.pumpAndSettle();
    expect(find.text('Preview focus chime'), findsOneWidget);
    expect(find.text('Preview break chime'), findsOneWidget);

    await tester.tap(focusChime);
    await tester.pumpAndSettle();
    expect(sound.events, contains('focusChime'));

    await tester.tap(breakChime);
    await tester.pumpAndSettle();
    expect(sound.events, contains('breakChime'));

    expect(tester.takeException(), isNull);
  });

  testWidgets('Ambient brown noise follows the timer run state', (
    WidgetTester tester,
  ) async {
    final _SpySoundService sound = _SpySoundService();

    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: sound,
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );
    await tester.pumpAndSettle();

    // Enable the ambience in Settings -> Notifications.
    await tester.tap(find.widgetWithText(TextButton, 'Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Notifications'));
    await tester.pumpAndSettle();

    final Finder ambientSwitch = find.byKey(const Key('ambient_noise_switch'));
    await tester.ensureVisible(ambientSwitch);
    await tester.pumpAndSettle();
    await tester.tap(ambientSwitch);
    await tester.pumpAndSettle();

    // The switch is on, so the ambient volume slider becomes interactive.
    final Slider ambientSlider = tester.widget<Slider>(
      find.descendant(
        of: find.byKey(const Key('ambient_volume_slider')),
        matching: find.byType(Slider),
      ),
    );
    expect(ambientSlider.onChanged, isNotNull);

    // Back to the timer and start a pomodoro.
    await tester.tap(find.widgetWithText(TextButton, 'Timer'));
    await tester.pumpAndSettle();

    sound.events.clear();
    await tester.tap(find.text('START'));
    await tester.pump();
    expect(sound.events, <String>['start']);

    // Pausing stops the ambience.
    await tester.tap(find.text('PAUSE'));
    await tester.pump();
    expect(sound.events.last, 'stop');

    // Resuming restarts it.
    await tester.tap(find.text('RESUME'));
    await tester.pump();
    expect(sound.events.last, 'start');

    // Skipping to a break stops it, because the phase is no longer Pomodoro.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.pump();
    expect(sound.events.last, 'stop');
  });

  testWidgets('Ambient volume slider responds to a mouse drag', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: _SpySoundService(),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(TextButton, 'Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Notifications'));
    await tester.pumpAndSettle();

    final Finder ambientSwitch = find.byKey(const Key('ambient_noise_switch'));
    await tester.ensureVisible(ambientSwitch);
    await tester.pumpAndSettle();
    await tester.tap(ambientSwitch);
    await tester.pumpAndSettle();

    // Drag the thumb from 40% to 70% of the track with a real pointer
    // gesture; divisions=20 snaps the result to exactly 0.7.
    final Finder sliderFinder = find.descendant(
      of: find.byKey(const Key('ambient_volume_slider')),
      matching: find.byType(Slider),
    );
    final Rect track = tester.getRect(sliderFinder);
    final TestGesture gesture = await tester.startGesture(
      Offset(track.left + track.width * 0.4, track.center.dy),
    );
    await tester.pump();
    await gesture.moveTo(Offset(track.left + track.width * 0.7, track.center.dy));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final Slider updated = tester.widget<Slider>(sliderFinder);
    expect(updated.value, 0.7);
    expect(find.text('70%'), findsOneWidget);
  });

  testWidgets('First-run guide shows once and persists across launches', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    Future<void> pumpApp() => tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );

    await pumpApp();
    await tester.pumpAndSettle();

    // A fresh install sees the guide immediately, on step one.
    expect(find.byKey(const ValueKey<String>('first_run_guide')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('first_run_progress')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey<String>('first_run_next')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('first_run_progress')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey<String>('first_run_next')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('first_run_progress')),
      findsOneWidget,
    );

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('first_run_guide')), findsNothing);

    // A fresh launch on the same (now-seen) store must not show it again.
    await pumpApp();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('first_run_guide')), findsNothing);
  });

  testWidgets('First-run guide Skip persists the seen flag', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('first_run_guide')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('first_run_skip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('first_run_guide')), findsNothing);

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(LocalStorageService.onboardingSeenKey), isTrue);
  });

  testWidgets('Show first-run guide button reopens the guide', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocalStorageService.onboardingSeenKey: true,
    });
    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('first_run_guide')), findsNothing);

    await tester.tap(find.widgetWithText(TextButton, 'Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Application'));
    await tester.pumpAndSettle();

    final Finder showButton = find.byKey(
      const ValueKey<String>('show_guide_button'),
    );
    // The HELP section sits at the bottom of a lazily-built ListView, so it
    // has to be scrolled into existence before it can be tapped.
    final Finder categoryField = find.ancestor(
      of: find.text('New category'),
      matching: find.byType(TextField),
    );
    final Finder tabScrollable = find
        .ancestor(of: categoryField, matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(showButton, 300, scrollable: tabScrollable);
    await tester.pumpAndSettle();
    await tester.tap(showButton);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('first_run_guide')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('first_run_progress')),
      findsOneWidget,
    );
  });

  // The Application tab's lower sections live in a lazily-built ListView, so
  // they must be scrolled into existence before being tapped.
  Finder applicationTabScrollable() {
    return find
        .ancestor(
          of: find.text('New category'),
          matching: find.byType(Scrollable),
        )
        .first;
  }

  Future<void> openApplicationBackupSection(
    WidgetTester tester,
    Finder button,
  ) async {
    await tester.tap(find.widgetWithText(TextButton, 'Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Application'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      button,
      300,
      scrollable: applicationTabScrollable(),
    );
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('Export backup JSON copies schema-v1 JSON and confirms', (
    WidgetTester tester,
  ) async {
    String? clipboardText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall call) async {
            if (call.method == 'Clipboard.setData') {
              clipboardText =
                  (call.arguments as Map<Object?, Object?>)['text'] as String?;
            }
            return null;
          },
        );
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );

    final Finder exportButton = find.byKey(
      const ValueKey<String>('export_backup_button'),
    );
    await openApplicationBackupSection(tester, exportButton);

    expect(find.text('Backup JSON copied to clipboard'), findsOneWidget);
    expect(clipboardText, isNotNull);
    final Map<String, dynamic> doc =
        jsonDecode(clipboardText!) as Map<String, dynamic>;
    expect(doc['schemaVersion'], 1);
    expect(doc['app'], 'pomodoro_tracker');
    expect(doc.containsKey('onboardingSeen'), isFalse);
    expect(doc['settings'], isA<Map<String, dynamic>>());
    expect(doc['tasks'], isA<List<Object?>>());
    expect(doc['sessions'], isA<List<Object?>>());
    expect(DateTime.tryParse(doc['exportedAt'] as String), isNotNull);
  });

  testWidgets('Import backup dialog rejects invalid JSON and keeps state', (
    WidgetTester tester,
  ) async {
    final PomodoroTask seed = PomodoroTask(
      id: 'seed-1',
      title: 'Keep me',
      bucket: TaskBucket.today,
      categoryId: 'personal',
      createdAt: DateTime(2026, 12, 1),
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocalStorageService.onboardingSeenKey: true,
      LocalStorageService.tasksKey: jsonEncode(
        <Map<String, dynamic>>[seed.toJson()],
      ),
    });

    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );

    final Finder importButton = find.byKey(
      const ValueKey<String>('import_backup_button'),
    );
    await openApplicationBackupSection(tester, importButton);

    await tester.enterText(
      find.byKey(const ValueKey<String>('import_backup_field')),
      'not json',
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('import_backup_confirm')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('import_backup_error')),
      findsOneWidget,
    );
    // The dialog stays open so the user can fix the paste.
    expect(
      find.byKey(const ValueKey<String>('import_backup_field')),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // The seeded task survived the rejected import.
    await tester.tap(find.widgetWithText(TextButton, 'Timer'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(TodoSection),
        matching: find.text('Keep me'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Import backup restores settings, tasks, and sessions end-to-end', (
    WidgetTester tester,
  ) async {
    final PomodoroTask oldTask = PomodoroTask(
      id: 'old-1',
      title: 'Old task',
      bucket: TaskBucket.today,
      categoryId: 'personal',
      createdAt: DateTime(2026, 1, 1),
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocalStorageService.onboardingSeenKey: true,
      LocalStorageService.tasksKey: jsonEncode(
        <Map<String, dynamic>>[oldTask.toJson()],
      ),
    });

    final PomodoroTask newTask = PomodoroTask(
      id: 'new-1',
      title: 'New task',
      bucket: TaskBucket.today,
      categoryId: 'deep',
      createdAt: DateTime(2026, 12, 1),
    );
    final PomodoroSessionRecord session = PomodoroSessionRecord(
      id: 's-1',
      completedAt: DateTime(2026, 12, 30, 12),
      durationMinutes: 25,
      phase: TimerPhase.pomodoro,
      taskTitle: 'New task',
      note: 'flowed well',
    );
    final String backup = BackupService.encode(
      settings: const TimerSettings().copyWith(
        themePreference: ThemePreference.dark,
        playAmbientNoise: true,
        ambientVolume: 0.4,
        categories: <FocusCategory>[
          FocusCategory(id: 'deep', name: 'deep work', colorValue: 0xFF7C3AED),
        ],
      ),
      tasks: <PomodoroTask>[newTask],
      sessions: <PomodoroSessionRecord>[session],
    );

    await tester.pumpWidget(
      PomodoroTrackerApp(
        soundService: SoundService(enabled: false),
        windowService: DesktopWindowService(enabled: false),
        trayService: TrayService(enabled: false),
        notificationService: DesktopNotificationService(enabled: false),
      ),
    );

    final Finder importButton = find.byKey(
      const ValueKey<String>('import_backup_button'),
    );
    await openApplicationBackupSection(tester, importButton);

    await tester.enterText(
      find.byKey(const ValueKey<String>('import_backup_field')),
      backup,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('import_backup_confirm')),
    );
    await tester.pumpAndSettle();

    // Dialog closed and the restore summary shown.
    expect(
      find.byKey(const ValueKey<String>('import_backup_field')),
      findsNothing,
    );
    expect(
      find.textContaining('Restored 1 tasks and 1 sessions'),
      findsOneWidget,
    );
    // Settings restored: the theme preference came back as dark. The backup
    // section scrolled the lazily-built ListView down, so scroll back up to
    // the Appearance section before inspecting the theme control. Anchor on
    // the still-visible DATA & BACKUP row, not on a disposed top section.
    await tester.drag(
      find
          .ancestor(
            of: find.text('DATA & BACKUP'),
            matching: find.byType(Scrollable),
          )
          .first,
      const Offset(0, 800),
    );
    await tester.pumpAndSettle();
    final SegmentedButton<ThemePreference> themeButton = tester.widget(
      find.byType(SegmentedButton<ThemePreference>),
    );
    expect(themeButton.selected, <ThemePreference>{ThemePreference.dark});

    // Tasks restored end-to-end.
    await tester.tap(find.widgetWithText(TextButton, 'Timer'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(TodoSection),
        matching: find.text('New task'),
      ),
      findsOneWidget,
    );
    expect(find.text('Old task'), findsNothing);
  });

  group('Step 12 heatmap and category breakdown', () {
    Future<void> pumpStats(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final StatsController stats = StatsController();
      final DateTime now = DateTime.now();
      stats.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        categoryId: 'deep',
        completedAt: now.subtract(const Duration(hours: 3)),
      );
      stats.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        categoryId: 'deep',
        completedAt: now.subtract(const Duration(hours: 5)),
      );
      stats.recordSession(
        phase: TimerPhase.pomodoro,
        durationMinutes: 25,
        categoryId: 'personal',
        completedAt: now.subtract(const Duration(days: 1, hours: 2)),
      );
      // Breaks must never reach the heatmap or the breakdown.
      stats.recordSession(
        phase: TimerPhase.shortBreak,
        durationMinutes: 5,
        categoryId: 'deep',
        completedAt: now.subtract(const Duration(hours: 4)),
      );
      addTearDown(stats.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatsScreen(
              statsController: stats,
              dailyGoal: 4,
              categories: const <FocusCategory>[
                FocusCategory(
                  id: 'deep',
                  name: 'deep',
                  colorValue: 0xFF7C3AED,
                ),
                FocusCategory.personal,
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('renders both cards at 1280x720 without overflow', (
      WidgetTester tester,
    ) async {
      await pumpStats(tester, const Size(1280, 720));
      expect(find.byKey(const ValueKey('stats_heatmap_card')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('stats_category_breakdown_card')),
        findsOneWidget,
      );
      expect(find.text('By Category'), findsOneWidget);
      expect(find.text('Focus Activity (12 Weeks)'), findsOneWidget);
      // 84 keyed cells, one Tooltip per cell.
      expect(
        find.byWidgetPredicate(
          (Widget widget) =>
              widget is Container && '${widget.key}'.contains('heatmap_cell_'),
        ),
        findsNWidgets(84),
      );
      final String todayKey = logicalDayKey(DateTime.now(), 0);
      expect(find.byKey(Key('heatmap_cell_$todayKey')), findsOneWidget);
      // deep = 50m of 75m total -> 67%; personal = 25m -> 33%.
      expect(find.text('50m · 67%'), findsOneWidget);
      expect(find.text('25m · 33%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders both cards at 260px without overflow', (
      WidgetTester tester,
    ) async {
      await pumpStats(tester, const Size(260, 640));
      expect(find.byKey(const ValueKey('stats_heatmap_card')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('stats_category_breakdown_card')),
        findsOneWidget,
      );
      expect(find.text('50m · 67%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('P1 command center', () {
    test('TimerRingPainter repaints only when its inputs change', () {
      const TimerRingPainter base = TimerRingPainter(
        progress: 0.5,
        activeColor: Color(0xFFD9534F),
        trackColor: Color(0xFF2E2729),
      );
      expect(base.shouldRepaint(base), isFalse);
      expect(
        base.shouldRepaint(
          const TimerRingPainter(
            progress: 0.6,
            activeColor: Color(0xFFD9534F),
            trackColor: Color(0xFF2E2729),
          ),
        ),
        isTrue,
      );
      expect(
        base.shouldRepaint(
          const TimerRingPainter(
            progress: 0.5,
            activeColor: Color(0xFF47B0A8),
            trackColor: Color(0xFF2E2729),
          ),
        ),
        isTrue,
      );
      expect(
        base.shouldRepaint(
          const TimerRingPainter(
            progress: 0.5,
            activeColor: Color(0xFFD9534F),
            trackColor: Color(0xFF2E2729),
            strokeWidth: 5,
          ),
        ),
        isTrue,
      );
    });

    testWidgets('TimerRingPainter renders cleanly at any progress', (
      WidgetTester tester,
    ) async {
      Widget build(double progress) {
        return MaterialApp(
          home: Center(
            child: SizedBox(
              width: 280,
              height: 280,
              child: CustomPaint(
                painter: TimerRingPainter(
                  progress: progress,
                  activeColor: const Color(0xFFD9534F),
                  trackColor: const Color(0xFF2E2729),
                ),
              ),
            ),
          ),
        );
      }

      // Negative and above-one progress clamp without throwing.
      for (final double progress in <double>[-0.2, 0.0, 0.5, 1.0, 1.4]) {
        await tester.pumpWidget(build(progress));
        expect(tester.takeException(), isNull, reason: 'progress=$progress');
      }
    });

    testWidgets(
      'two-column command center at 880x720, single column at 360x640',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(880, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          PomodoroTrackerApp(
            soundService: SoundService(enabled: false),
            windowService: DesktopWindowService(enabled: false),
            trayService: TrayService(enabled: false),
            notificationService: DesktopNotificationService(enabled: false),
          ),
        );
        await tester.pumpAndSettle();

        // Desktop: focus stage + docked task rail.
        expect(find.byType(TimerCard), findsOneWidget);
        expect(find.byKey(const ValueKey<String>('task_rail')), findsOneWidget);
        expect(find.byType(TodoSection), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Narrow: the rail dissolves into a single scrollable column.
        tester.view.physicalSize = const Size(360, 640);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey<String>('task_rail')), findsNothing);
        expect(find.byType(TimerCard), findsOneWidget);
        expect(find.byType(TodoSection), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('P2 motion', () {
    testWidgets('PressableScale scales down on press and restores on release', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: PressableScale(
              child: SizedBox(
                width: 120,
                height: 44,
                child: ColoredBox(
                  color: const Color(0xFF333333),
                  child: const Center(
                    child: Text('GO', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final Finder scaleFinder = find.byType(AnimatedScale);
      expect(scaleFinder, findsOneWidget);

      final Offset center = tester.getCenter(find.byType(PressableScale));
      final TestGesture gesture = await tester.startGesture(center);
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, 0.96);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, 1.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PressableScale stays at 1.0 when animations are disabled', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder:
                (BuildContext context) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(disableAnimations: true),
                  child: Center(
                    child: PressableScale(
                      child: SizedBox(
                        width: 120,
                        height: 44,
                        child: ColoredBox(
                          color: const Color(0xFF333333),
                          child: const Center(
                            child: Text(
                              'GO',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
          ),
        ),
      );

      final Finder scaleFinder = find.byType(AnimatedScale);
      final Offset center = tester.getCenter(find.byType(PressableScale));
      final TestGesture gesture = await tester.startGesture(center);
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, 1.0);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, 1.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'rolling timer digits render without overflow at 260px and 1280px',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(260, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        // Injectable clock so a single tick is deterministic under fake time.
        DateTime fakeNow = DateTime(2026, 1, 1);
        final TimerController controller = TimerController(
          clock: () => fakeNow,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: Center(child: TimerCard(controller: controller)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Idle digits at the tightest supported width.
        expect(find.text('25 : 00'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Start, then advance the injected clock by exactly one second.
        await tester.tap(find.text('START'));
        await tester.pump();
        fakeNow = fakeNow.add(const Duration(seconds: 1));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pumpAndSettle();

        // The changed digits rolled to the new value with zero exceptions.
        expect(find.text('24 : 59'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Same widget survives the wide desktop viewport with one more tick.
        tester.view.physicalSize = const Size(1280, 720);
        await tester.pumpAndSettle();
        expect(find.byType(TimerCard), findsOneWidget);
        fakeNow = fakeNow.add(const Duration(seconds: 1));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pumpAndSettle();
        expect(find.text('24 : 58'), findsOneWidget);
        expect(tester.takeException(), isNull);

        controller.dispose();
      },
    );

    testWidgets('phase switch animates and settles cleanly', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(880, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        PomodoroTrackerApp(
          soundService: SoundService(enabled: false),
          windowService: DesktopWindowService(enabled: false),
          trayService: TrayService(enabled: false),
          notificationService: DesktopNotificationService(enabled: false),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Short Break'));
      await tester.pumpAndSettle();

      // The phase actually switched and every animation settled.
      expect(find.text('05 : 00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('P3 instantness + shortcuts', () {
    Future<void> pumpApp(WidgetTester tester) async {
      await tester.pumpWidget(
        PomodoroTrackerApp(
          soundService: SoundService(enabled: false),
          windowService: DesktopWindowService(enabled: false),
          trayService: TrayService(enabled: false),
          notificationService: DesktopNotificationService(enabled: false),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('start paints the running state on the next frame', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(find.text('START'));
      // ONE frame, no settle: the run state must paint immediately.
      await tester.pump();
      expect(find.text('PAUSE'), findsOneWidget);
      expect(find.text('START'), findsNothing);
      // Pause cancels the ticker so no timer outlives the test.
      await tester.tap(find.text('PAUSE'));
      await tester.pumpAndSettle();
    });

    testWidgets('task completion paints optimistically', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      final Finder addButton = find.byIcon(Icons.add);
      await tester.ensureVisible(addButton);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Write report');
      await tester.tap(addButton);
      await tester.pump();
      expect(find.text('Write report'), findsWidgets);

      // Open the task row menu and mark it done.
      final Finder rowMenu = find
          .ancestor(
            of: find.byIcon(Icons.drag_handle),
            matching: find.byType(Row),
          )
          .first;
      await tester.tap(
        find.descendant(
          of: rowMenu,
          matching: find.byType(PopupMenuButton<String>),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark as done'));
      // ONE frame: the completed task vanishes without awaiting storage.
      await tester.pump();
      expect(find.text('Write report'), findsNothing);
    });

    testWidgets('Space toggles start and pause', (WidgetTester tester) async {
      await pumpApp(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(find.text('PAUSE'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(find.text('RESUME'), findsOneWidget);

      // Esc stops back to idle so no ticker outlives the test.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('START'), findsOneWidget);
    });

    testWidgets('digit keys jump between phases', (WidgetTester tester) async {
      await pumpApp(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await tester.pump();
      // Short Break idle: 5-minute countdown, START + SKIP controls.
      expect(find.text('05 : 00'), findsOneWidget);
      expect(find.text('SKIP'), findsOneWidget);
      expect(find.text('START'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
      await tester.pump();
      // Long Break idle: 15-minute countdown.
      expect(find.text('15 : 00'), findsOneWidget);
      expect(find.text('SKIP'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      await tester.pump();
      // Back to Pomodoro: no SKIP, START available.
      expect(find.text('25 : 00'), findsOneWidget);
      expect(find.text('START'), findsOneWidget);
      expect(find.text('SKIP'), findsNothing);
    });

    testWidgets('S skips a running pomodoro', (WidgetTester tester) async {
      await pumpApp(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(find.text('PAUSE'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.pump();
      // Skipped into an idle break: START + SKIP, never PAUSE.
      expect(find.text('PAUSE'), findsNothing);
      expect(find.text('SKIP'), findsOneWidget);
      expect(find.text('START'), findsOneWidget);
    });

    testWidgets('shortcuts are suppressed while typing', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await tester.showKeyboard(find.byType(TextField).first);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      // The timer did NOT start; the space went to the text field.
      expect(find.text('START'), findsOneWidget);
      expect(find.text('PAUSE'), findsNothing);
    });

    testWidgets('controls and phase segments expose shortcut tooltips', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      // Idle pomodoro: START advertises Space, STOP advertises Esc.
      expect(
        find.byTooltip('Start (Space)'),
        findsOneWidget,
      );
      expect(find.byTooltip('Stop (Esc)'), findsOneWidget);
      // Phase segments advertise their digit hotkeys.
      expect(find.byTooltip('Pomodoro (1)'), findsOneWidget);
      expect(find.byTooltip('Short Break (2)'), findsOneWidget);
      expect(find.byTooltip('Long Break (3)'), findsOneWidget);
    });
  });

  group('P4 tray, right-click, and mini parity', () {
    test('tray menu exposes a mini-mode entry and a state-aware toggle', () {
      List<MenuItem> items = TrayService.buildMenuItems(
        TimerRunState.idle,
        TimerPhase.pomodoro,
      );
      expect(
        items.map((MenuItem item) => item.key),
        containsAll(<String>['show', 'toggle', 'stop', 'skip', 'mini', 'quit']),
      );
      expect(
        items.firstWhere((MenuItem item) => item.key == 'mini').label,
        'Mini Mode',
      );
      expect(
        items.firstWhere((MenuItem item) => item.key == 'toggle').label,
        'Start',
      );

      items = TrayService.buildMenuItems(
        TimerRunState.running,
        TimerPhase.pomodoro,
      );
      expect(
        items.firstWhere((MenuItem item) => item.key == 'toggle').label,
        'Pause',
      );

      items = TrayService.buildMenuItems(
        TimerRunState.paused,
        TimerPhase.pomodoro,
      );
      expect(
        items.firstWhere((MenuItem item) => item.key == 'toggle').label,
        'Resume',
      );
    });

    test('tray tooltip pairs the countdown with the phase label', () {
      expect(
        TrayService.trayTooltip('25:00', TimerPhase.pomodoro),
        '25:00 · Focus',
      );
      expect(
        TrayService.trayTooltip('04:59', TimerPhase.shortBreak),
        '04:59 · Short Break',
      );
      expect(
        TrayService.trayTooltip('15:00', TimerPhase.longBreak),
        '15:00 · Long Break',
      );
    });

    testWidgets(
      'right-click on a task row completes it via the context menu',
      (WidgetTester tester) async {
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
        final TimerController timerController = TimerController(
          settings: const TimerSettings(
            pomodoroMinutes: 25,
            shortBreakMinutes: 5,
            longBreakMinutes: 15,
            dailyGoal: 8,
            clearDoneDaily: true,
            playAlarmSound: true,
            notifyOneMinuteLeft: false,
            playTickingSound: false,
          ),
        );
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
        expect(find.text('科研'), findsOneWidget);

        await tester.tap(
          find.byIcon(Icons.drag_handle),
          buttons: kSecondaryButton,
        );
        await tester.pumpAndSettle();
        expect(find.text('Mark as done'), findsOneWidget);

        await tester.tap(find.text('Mark as done'));
        await tester.pumpAndSettle();

        expect(taskController.allTasks.single.isCompleted, isTrue);
        // Completed tasks leave the today list by default.
        expect(taskController.todayTasks, isEmpty);
        expect(find.text('科研'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'mini mode pressables are wrapped in PressableScale and render clean',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(300, 180);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 280,
                    maxWidth: 280,
                    minHeight: 160,
                    maxHeight: 160,
                  ),
                  child: MiniTimerView(
                    controller: TimerController(
                      settings: const TimerSettings(
                        pomodoroMinutes: 25,
                        shortBreakMinutes: 5,
                        longBreakMinutes: 15,
                        dailyGoal: 8,
                        clearDoneDaily: true,
                        playAlarmSound: true,
                        notifyOneMinuteLeft: false,
                        playTickingSound: false,
                      ),
                    ),
                    isPinned: true,
                    onTogglePin: () {},
                    onExpand: () {},
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('25 : 00'), findsOneWidget);
        expect(find.text('START'), findsOneWidget);
        // P2 parity: every pressable in mini mode scales on press.
        expect(find.byType(PressableScale), findsWidgets);
        expect(
          find.ancestor(
            of: find.text('START'),
            matching: find.byType(PressableScale),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('P6 empty states and onboarding visuals', () {
    testWidgets('empty TODO list renders the designed empty state', (
      WidgetTester tester,
    ) async {
      final TaskController taskController = TaskController();
      final TimerController timerController = TimerController(
        settings: const TimerSettings(
          pomodoroMinutes: 25,
          shortBreakMinutes: 5,
          longBreakMinutes: 15,
        ),
      );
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

      expect(find.text('Nothing queued'), findsOneWidget);
      expect(
        find.text('Press Space or add a task above to begin.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
