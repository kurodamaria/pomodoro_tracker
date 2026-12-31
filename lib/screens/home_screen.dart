import 'package:flutter/material.dart';

import '../models/task_models.dart';
import '../state/task_controller.dart';
import '../state/timer_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/timer_card.dart';
import '../widgets/todo_section.dart';

/// The Command Center: at >=760px a two-column layout (focused timer stage
/// left, docked task rail right, hairline divider between); below that a
/// single scrollable column that stays overflow-free down to 260px.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.taskController,
    required this.categories,
    this.onToggleMiniMode,
  });

  final TimerController controller;
  final TaskController taskController;

  /// Configured focus categories passed down to the TODO section.
  final List<FocusCategory> categories;

  final VoidCallback? onToggleMiniMode;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth >= 760) {
          return _buildTwoColumn(context);
        }
        return _buildSingleColumn(context);
      },
    );
  }

  Widget _buildTwoColumn(BuildContext context) {
    final AppPalette palette = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: TimerCard(
                  controller: controller,
                  onToggleMiniMode: onToggleMiniMode,
                ),
              ),
            ),
          ),
        ),
        Container(width: 1, color: palette.hairline),
        SizedBox(
          key: const ValueKey<String>('task_rail'),
          width: 320,
          child: ColoredBox(
            color: palette.surface,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TodoSection(
                taskController: taskController,
                timerController: controller,
                categories: categories,
                docked: true,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSingleColumn(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              TimerCard(
                controller: controller,
                onToggleMiniMode: onToggleMiniMode,
              ),
              const SizedBox(height: 24),
              TodoSection(
                taskController: taskController,
                timerController: controller,
                categories: categories,
              ),
            ],
          ),
        ),
      ),
    );
  }
}