import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_tracker/models/task_models.dart';
import 'package:pomodoro_tracker/models/timer_models.dart';
import 'package:pomodoro_tracker/state/task_controller.dart';

void main() {
  group('TaskController', () {
    test('addTask trims, ignores blanks, and inserts newest first', () {
      final controller = TaskController();

      controller.addTask(title: '  First  ');
      controller.addTask(title: '   ');
      controller.addTask(title: 'Second', categoryId: 'work');

      final List<PomodoroTask> tasks = controller.todayTasks;
      expect(tasks.length, 2);
      expect(tasks.first.title, 'Second');
      expect(tasks.last.title, 'First');
      expect(tasks.last.categoryId, FocusCategory.personal.id);
    });

    test('incrementEstimate and decrementEstimate clamp at one', () {
      final controller = TaskController();
      controller.addTask(title: 'Task', estimatedPomodoros: 2);
      final String id = controller.todayTasks.single.id;

      controller.incrementEstimate(id);
      expect(controller.todayTasks.single.estimatedPomodoros, 3);

      controller.decrementEstimate(id);
      controller.decrementEstimate(id);
      controller.decrementEstimate(id);
      expect(controller.todayTasks.single.estimatedPomodoros, 1);
    });

    test('splitTask divides a multi-pomodoro task in two', () {
      final controller = TaskController();
      controller.addTask(title: 'Big', estimatedPomodoros: 5);
      final String id = controller.todayTasks.single.id;

      controller.splitTask(id);

      final List<PomodoroTask> tasks = controller.todayTasks;
      expect(tasks.length, 2);
      expect(tasks[0].estimatedPomodoros, 3);
      expect(tasks[1].estimatedPomodoros, 2);
      expect(tasks[1].bucket, TaskBucket.today);

      // A single-pomodoro task is left untouched.
      controller.addTask(title: 'Small');
      final String smallId = controller.todayTasks.first.id;
      controller.splitTask(smallId);
      expect(controller.todayTasks.length, 3);
    });

    test('moveTaskToBucket relocates a task', () {
      final controller = TaskController();
      controller.addTask(title: 'Move me');
      final String id = controller.todayTasks.single.id;

      controller.moveTaskToBucket(id, TaskBucket.tomorrow);

      expect(controller.todayTasks, isEmpty);
      expect(controller.tasksForBucket(TaskBucket.tomorrow).single.id, id);
    });

    test('recordCompletedPomodoroOnActiveTask tracks and completes', () {
      final controller = TaskController();
      controller.addTask(title: 'Focus', estimatedPomodoros: 2);

      controller.recordCompletedPomodoroOnActiveTask();
      expect(controller.todayTasks.single.completedPomodoros, 1);
      expect(controller.todayTasks.single.isCompleted, isFalse);

      controller.recordCompletedPomodoroOnActiveTask();
      // The task reached its estimate and is hidden from today by default.
      expect(controller.todayTasks, isEmpty);
      expect(controller.tasksForBucket(TaskBucket.today), isEmpty);
    });

    test('setCategoryFilter narrows todayTasks', () {
      final controller = TaskController();
      controller.addTask(title: 'Personal');
      controller.addTask(title: 'Work', categoryId: 'work');

      controller.setCategoryFilter('work');
      expect(controller.todayTasks.length, 1);
      expect(controller.todayTasks.single.categoryId, 'work');
      expect(controller.countForCategory('personal'), 1);

      controller.setCategoryFilter(null);
      expect(controller.todayTasks.length, 2);
    });

    test('syncSettings reassigns orphaned tasks and clears stale filter', () {
      final controller = TaskController();
      controller.addTask(title: 'Orphan', categoryId: 'research');
      controller.addTask(title: 'Known', categoryId: 'work');
      final String orphanId = controller
          .todayTasks.firstWhere((task) => task.title == 'Orphan')
          .id;

      // A stale filter on a category the settings no longer define.
      controller.setCategoryFilter('research');
      expect(controller.categoryFilter, 'research');
      expect(controller.todayTasks.length, 1);

      const TimerSettings settings = TimerSettings(
        categories: <FocusCategory>[
          FocusCategory(id: 'personal', name: 'personal', colorValue: 0xFF4C9195),
          FocusCategory(id: 'work', name: 'work', colorValue: 0xFF457CA3),
        ],
      );
      controller.syncSettings(settings);

      // The stale filter is dropped and the orphan falls back to the first
      // configured category, while known categories survive untouched.
      expect(controller.categoryFilter, isNull);
      expect(controller.todayTasks.length, 2);
      expect(
        controller.todayTasks.firstWhere((task) => task.id == orphanId)
            .categoryId,
        'personal',
      );
      expect(
        controller.todayTasks.firstWhere((task) => task.title == 'Known')
            .categoryId,
        'work',
      );
    });

    test('activeTask is the first uncompleted task in the today bucket', () {
      final controller = TaskController();
      controller.addTask(title: 'Later', bucket: TaskBucket.later);
      controller.addTask(title: 'Second today');
      controller.addTask(title: 'First today');

      expect(controller.activeTask?.title, 'First today');

      controller.toggleComplete(controller.activeTask!.id);
      expect(controller.activeTask?.title, 'Second today');

      controller.toggleComplete(controller.activeTask!.id);
      expect(controller.activeTask?.title, isNull);
    });

    test('remainingMinutesToday counts only unfinished today work', () {
      final controller = TaskController();
      controller.addTask(title: 'Queued', estimatedPomodoros: 2);
      controller.addTask(title: 'Tomorrow plan', bucket: TaskBucket.tomorrow,
          estimatedPomodoros: 4);

      expect(controller.remainingMinutesToday(25), 50);

      controller.addTask(title: 'Finished', estimatedPomodoros: 3);
      controller.toggleComplete(controller.todayTasks.first.id);
      expect(controller.remainingMinutesToday(25), 50);
    });
    test('remainingMinutesToday clamps a task finished past its estimate', () {
      final controller = TaskController();
      controller.addTask(title: 'Overdone', estimatedPomodoros: 1);

      controller.recordCompletedPomodoroOnActiveTask();
      controller.recordCompletedPomodoroOnActiveTask();

      expect(controller.activeTask, isNull);
      expect(controller.remainingMinutesToday(25), 0);
    });

    test('clearCompletedTasks drops finished tasks in every bucket', () {
      final controller = TaskController();
      // Reveal completed tasks so their removal is observable at all.
      controller.syncSettings(
        const TimerSettings(removeCompletedFromTodo: false),
      );

      controller.addTask(title: 'Done today');
      final String todayId = controller.todayTasks.single.id;
      controller.toggleComplete(todayId);
      expect(controller.todayTasks.single.isCompleted, isTrue);

      controller.addTask(title: 'Done elsewhere', bucket: TaskBucket.week);
      final String weekId = controller.tasksForBucket(TaskBucket.week).single.id;
      controller.toggleComplete(weekId);

      controller.clearCompletedTasks();

      expect(controller.todayTasks, isEmpty);
      // The Week copy can never be listed again: no view renders a completed
      // task, and its id is gone from the backing list.
      controller.moveTaskToBucket(weekId, TaskBucket.today);
      expect(controller.todayTasks, isEmpty);
    });

    test('updateTask keeps identity and progress, edits text and category', () {
      final controller = TaskController();
      controller.addTask(title: 'Draft', estimatedPomodoros: 3);
      final PomodoroTask created = controller.todayTasks.single;
      controller.recordCompletedPomodoroOnActiveTask();

      controller.updateTask(created.id, title: '  Final  ',
          categoryId: 'work');

      final PomodoroTask updated = controller.todayTasks.single;
      expect(updated.id, created.id);
      expect(updated.title, 'Final');
      expect(updated.categoryId, 'work');
      expect(updated.estimatedPomodoros, 3);
      expect(updated.completedPomodoros, 1);

      controller.updateTask(created.id, title: '   ',
          categoryId: 'personal');
      expect(controller.todayTasks.single.title, 'Final');
    });

    test('moving a task out of Today hands activeTask to the next one', () {
      final controller = TaskController();
      controller.addTask(title: 'Keep');
      controller.addTask(title: 'Shelve');
      final PomodoroTask shelved = controller.todayTasks.first;

      controller.moveTaskToBucket(shelved.id, TaskBucket.inbox);
      expect(controller.activeTask?.title, 'Keep');

      controller.moveTaskToBucket(shelved.id, TaskBucket.today);
      expect(controller.activeTask?.title, 'Shelve');
    });

    test('estimatedFinishTimesToday accumulates in queue order', () {
      final controller = TaskController();
      final DateTime now = DateTime(2026, 5, 1, 9);

      // Newest goes to the top, so the queue is: Long task, Short task.
      controller.addTask(title: 'Short task', estimatedPomodoros: 3);
      controller.addTask(title: 'Long task', estimatedPomodoros: 4);

      final PomodoroTask longTask = controller.todayTasks[0];
      final PomodoroTask shortTask = controller.todayTasks[1];
      expect(longTask.title, 'Long task');

      final Map<String, DateTime> finishTimes =
          controller.estimatedFinishTimesToday(pomodoroMinutes: 25, now: now);
      expect(finishTimes[longTask.id], now.add(const Duration(minutes: 100)));
      expect(finishTimes[shortTask.id], now.add(const Duration(minutes: 175)));

      controller.toggleComplete(longTask.id);
      final Map<String, DateTime> after = controller
          .estimatedFinishTimesToday(pomodoroMinutes: 25, now: now);
      expect(after.containsKey(longTask.id), isFalse);
      expect(after.length, 1);
      expect(after[shortTask.id], now.add(const Duration(minutes: 75)));
    });
  });
}
