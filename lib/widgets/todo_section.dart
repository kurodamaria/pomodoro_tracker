import 'package:flutter/material.dart';

import '../models/task_models.dart';
import '../state/task_controller.dart';
import '../state/timer_controller.dart';
import '../theme/app_theme.dart';
import 'scheduler_dialog.dart';

/// The TODO list for today, with quick-add, reordering, and filters.
class TodoSection extends StatefulWidget {
  const TodoSection({
    super.key,
    required this.taskController,
    required this.timerController,
    required this.categories,
    this.docked = false,
  });

  final TaskController taskController;
  final TimerController timerController;

  /// Configured focus categories driving dropdowns, badges, and filters.
  final List<FocusCategory> categories;

  /// When true the section is docked inside the fixed-width task rail:
  /// the list becomes the scrollable middle of a full-height column
  /// (quick-add anchored top, filters + finish ETA pinned bottom).
  final bool docked;

  @override
  State<TodoSection> createState() => _TodoSectionState();
}

class _TodoSectionState extends State<TodoSection> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  String _category = FocusCategory.personal.id;

  /// The selected category, falling back to the first configured one when
  /// the selection was deleted.
  String get _effectiveCategory {
    for (final FocusCategory category in widget.categories) {
      if (category.id == _category) {
        return _category;
      }
    }
    return widget.categories.first.id;
  }

  /// Resolves [id] to a configured category, or a neutral placeholder when
  /// the id is stale (e.g. an unsynced orphan).
  FocusCategory _resolveCategory(String id) {
    for (final FocusCategory category in widget.categories) {
      if (category.id == id) {
        return category;
      }
    }
    return FocusCategory(id: id, name: id, colorValue: 0xFF9E9E9E);
  }

  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _addTask() {
    widget.taskController.addTask(
      title: _textController.text,
      categoryId: _effectiveCategory,
    );
    _textController.clear();
    _focusNode.requestFocus();
  }

  Future<void> _openScheduler() async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => SchedulerDialog(
        taskController: widget.taskController,
        categories: widget.categories,
      ),
    );
  }

  Future<void> _editTask(PomodoroTask task) async {
    final TextEditingController titleController =
        TextEditingController(text: task.title);
    String selectedCategory = task.categoryId;
    if (!widget.categories
        .any((FocusCategory category) => category.id == selectedCategory)) {
      selectedCategory = widget.categories.first.id;
    }

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Edit task'),
          content: StatefulBuilder(
            builder: (BuildContext context, StateSetter setDialogState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextField(
                    controller: titleController,
                    decoration: const InputDecoration(
                      hintText: 'Short description',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButton<String>(
                    value: selectedCategory,
                    isExpanded: true,
                    onChanged: (String? value) {
                      if (value != null) {
                        setDialogState(() => selectedCategory = value);
                      }
                    },
                    items: _categoryItems(),
                  ),
                ],
              );
            },
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('CANCEL'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('SAVE'),
            ),
          ],
        );
      },
    );

    if (saved == true) {
      widget.taskController.updateTask(
        task.id,
        title: titleController.text,
        categoryId: selectedCategory,
      );
    }
    titleController.dispose();
  }

  void _onMenuSelected(String action, PomodoroTask task) {
    switch (action) {
      case 'add':
        widget.taskController.incrementEstimate(task.id);
      case 'remove':
        widget.taskController.decrementEstimate(task.id);
      case 'done':
        widget.taskController.toggleComplete(task.id);
      case 'split':
        widget.taskController.splitTask(task.id);
      case 'edit':
        _editTask(task);
      case 'inbox':
        widget.taskController.moveTaskToBucket(task.id, TaskBucket.inbox);
      case 'tomorrow':
        widget.taskController.moveTaskToBucket(task.id, TaskBucket.tomorrow);
      case 'week':
        widget.taskController.moveTaskToBucket(task.id, TaskBucket.week);
      case 'later':
        widget.taskController.moveTaskToBucket(task.id, TaskBucket.later);
      case 'delete':
        widget.taskController.deleteTask(task.id);
    }
  }

  List<DropdownMenuItem<String>> _categoryItems() {
    return <DropdownMenuItem<String>>[
      for (final FocusCategory category in widget.categories)
        DropdownMenuItem<String>(
          value: category.id,
          child: Text(category.name),
        ),
    ];
  }

  String _formatTime(BuildContext context, DateTime time) {
    return MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(time),
      alwaysUse24HourFormat: MediaQuery.of(context).alwaysUse24HourFormat,
    );
  }

  /// 24-hour "HH:mm" without a space, for compact task rows.
  String _formatTimeCompact(DateTime time) {
    final TimeOfDay tod = TimeOfDay.fromDateTime(time);
    return '${tod.hour.toString().padLeft(2, '0')}:'
        '${tod.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(
        <Listenable>[widget.taskController, widget.timerController],
      ),
      builder: (BuildContext context, Widget? _) {
        final List<PomodoroTask> tasks = widget.taskController.todayTasks;
        final int pomodoroMinutes =
            widget.timerController.settings.pomodoroMinutes;
        final DateTime now = DateTime.now();
        final int remainingMinutes =
            widget.taskController.remainingMinutesToday(pomodoroMinutes);
        final Map<String, DateTime> finishTimes =
            widget.taskController.estimatedFinishTimesToday(
          pomodoroMinutes: pomodoroMinutes,
          now: now,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildHeader(context, tasks.length, remainingMinutes),
            const SizedBox(height: 12),
            _buildQuickAdd(context),
            const SizedBox(height: 12),
            if (widget.docked)
              Expanded(
                child: tasks.isEmpty
                    ? _buildEmptyState(context)
                    : _buildList(context, tasks, finishTimes),
              )
            else ...<Widget>[
              if (tasks.isEmpty)
                _buildEmptyState(context)
              else
                _buildList(context, tasks, finishTimes),
              const SizedBox(height: 12),
            ],
            _buildFooter(context, remainingMinutes, now),
          ],
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, int count, int minutes) {
    return Row(
      children: <Widget>[
        Text(
          'TODO · $count / ${minutes}m',
          style: TextStyle(
            color: context.palette.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Divider(color: context.palette.hairline, thickness: 1),
        ),
      ],
    );
  }

  DropdownButton<String> _categoryDropdown({required bool expanded}) {
    return DropdownButton<String>(
      value: _effectiveCategory,
      isExpanded: expanded,
      underline: const SizedBox.shrink(),
      onChanged: (String? value) {
        if (value != null) {
          setState(() => _category = value);
        }
      },
      items: _categoryItems(),
    );
  }

  Widget _buildQuickAdd(BuildContext context) {
    final Widget addButton = IconButton(
      onPressed: _addTask,
      tooltip: 'Add task',
      icon: const Icon(Icons.add),
    );
    final Widget schedulerButton = IconButton(
      onPressed: _openScheduler,
      tooltip: 'Open scheduler',
      icon: const Icon(Icons.assignment_outlined),
    );
    final Widget input = TextField(
      controller: _textController,
      focusNode: _focusNode,
      decoration: const InputDecoration(
        hintText: 'Short description',
        isDense: true,
      ),
      onSubmitted: (_) => _addTask(),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth >= 420) {
          return Row(
            children: <Widget>[
              _categoryDropdown(expanded: false),
              const SizedBox(width: 8),
              Expanded(child: input),
              addButton,
              schedulerButton,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            input,
            Row(
              children: <Widget>[
                Expanded(child: _categoryDropdown(expanded: true)),
                addButton,
                schedulerButton,
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Text(
        'TODO list is empty. Try to add some tasks using the form above.',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: context.palette.textMuted,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }

  Widget _buildList(
    BuildContext context,
    List<PomodoroTask> tasks,
    Map<String, DateTime> finishTimes,
  ) {
    final bool docked = widget.docked;
    return ReorderableListView.builder(
      shrinkWrap: !docked,
      physics: docked ? null : const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: tasks.length,
      // ignore: deprecated_member_use
      onReorder: widget.taskController.reorderTodayTask,
      itemBuilder: (BuildContext context, int index) {
        return _buildRow(context, tasks[index], index, finishTimes);
      },
    );
  }

  Widget _buildRow(
    BuildContext context,
    PomodoroTask task,
    int index,
    Map<String, DateTime> finishTimes,
  ) {
    final DateTime? finishTime = finishTimes[task.id];
    final FocusCategory category = _resolveCategory(task.categoryId);
    final AppPalette palette = context.palette;
    return Padding(
      key: ValueKey<String>(task.id),
      padding: const EdgeInsets.symmetric(vertical: 4),
      // Compact rows (docked rail / narrow viewports) drop the category
      // chip and the "HH:mm" time so the fixed trailing controls always
      // fit without overflowing.
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool compact = constraints.maxWidth < 360;
          return GestureDetector(
            onSecondaryTapUp: (TapUpDetails details) {
              debugPrint('PT_DEBUG secondary tap up on row ${task.id}');
              _showRowContextMenu(context, details, task);
            },
            child: Row(
              children: <Widget>[
                ReorderableDragStartListener(
                index: index,
                child: Icon(
                  Icons.drag_handle,
                  size: 20,
                  color: palette.textMuted,
                ),
              ),
              const SizedBox(width: 8),
              if (!compact) ...<Widget>[
                _CategoryChip(category: category),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  task.title,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.textPrimary),
                ),
              ),
              const SizedBox(width: 8),
              if (finishTime != null) ...<Widget>[
                Text(
                  compact
                      ? _formatTimeCompact(finishTime)
                      : _formatTime(context, finishTime),
                  style: TextStyle(
                    color: palette.textMuted,
                    fontSize: compact ? 11 : 12,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              InkWell(
                onTap: () => widget.taskController.incrementEstimate(task.id),
                borderRadius: BorderRadius.circular(AppTheme.controlRadius),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: palette.focusAccent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppTheme.controlRadius),
                  ),
                  child: Text(
                    '${task.completedPomodoros}/${task.estimatedPomodoros}',
                    style: TextStyle(
                      color: palette.focusAccent,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Task actions',
                onSelected: (String value) => _onMenuSelected(value, task),
                itemBuilder: (BuildContext context) => const <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(value: 'add', child: Text('Add more')),
                  PopupMenuItem<String>(value: 'remove', child: Text('Remove one')),
                  PopupMenuItem<String>(value: 'done', child: Text('Mark as done')),
                  PopupMenuItem<String>(value: 'split', child: Text('Split')),
                  PopupMenuItem<String>(value: 'edit', child: Text('Edit')),
                  PopupMenuItem<String>(value: 'inbox', child: Text('Move to Inbox')),
                  PopupMenuItem<String>(
                    value: 'tomorrow',
                    child: Text('Set to Tomorrow'),
                  ),
                  PopupMenuItem<String>(value: 'week', child: Text('Set to Week')),
                  PopupMenuItem<String>(value: 'later', child: Text('Set to Later')),
                  PopupMenuItem<String>(value: 'delete', child: Text('Delete')),
                ],
              ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Native desktop right-click menu on a task row; reuses the same action
  /// callbacks and labels as the ⋮ popup menu.
  Future<void> _showRowContextMenu(
    BuildContext context,
    TapUpDetails details,
    PomodoroTask task,
  ) async {
    final String? action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        details.globalPosition.dx,
        details.globalPosition.dy,
        details.globalPosition.dx + 240,
        details.globalPosition.dy + 480,
      ),
      items: const <PopupMenuEntry<String>>[
        PopupMenuItem<String>(value: 'add', child: Text('Add more')),
        PopupMenuItem<String>(value: 'remove', child: Text('Remove one')),
        PopupMenuItem<String>(value: 'done', child: Text('Mark as done')),
        PopupMenuItem<String>(value: 'split', child: Text('Split')),
        PopupMenuItem<String>(value: 'edit', child: Text('Edit')),
        PopupMenuItem<String>(value: 'inbox', child: Text('Move to Inbox')),
        PopupMenuItem<String>(value: 'tomorrow', child: Text('Set to Tomorrow')),
        PopupMenuItem<String>(value: 'week', child: Text('Set to Week')),
        PopupMenuItem<String>(value: 'later', child: Text('Set to Later')),
        PopupMenuItem<String>(value: 'delete', child: Text('Delete')),
      ],
    );
    if (action != null) {
      _onMenuSelected(action, task);
    }
  }

  Widget _buildFooter(BuildContext context, int remainingMinutes, DateTime now) {
    final DateTime finish = now.add(Duration(minutes: remainingMinutes));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (remainingMinutes > 0) ...<Widget>[
          Text(
            'FINISH TIME · ${_formatTime(context, finish)}',
            style: TextStyle(
              color: context.palette.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 8,
          children: <Widget>[
            ChoiceChip(
              label: const Text('All'),
              selected: widget.taskController.categoryFilter == null,
              onSelected: (_) => widget.taskController.setCategoryFilter(null),
            ),
            for (final FocusCategory category in widget.categories)
              ChoiceChip(
                // Cut redundant category-count chrome when there are at most
                // two categories: the count adds noise, the name is enough.
                label: Text(
                  widget.categories.length <= 2
                      ? category.name
                      : '${category.name} · ${widget.taskController.countForCategory(category.id)}',
                ),
                selected: widget.taskController.categoryFilter == category.id,
                onSelected: (_) =>
                    widget.taskController.setCategoryFilter(category.id),
              ),
          ],
        ),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.category});

  final FocusCategory category;

  @override
  Widget build(BuildContext context) {
    final Color color = Color(category.colorValue);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppTheme.controlRadius),
      ),
      child: Text(
        category.name,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
