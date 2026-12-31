import 'package:flutter/material.dart';

import '../models/task_models.dart';
import '../models/timer_models.dart';
import '../services/backup_service.dart';
import '../services/sound_service.dart';
import '../state/settings_controller.dart';

/// Local app/timer/audio preferences, grouped into three tabs.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
    this.onTestNotification,
    this.soundService,
    required this.onShowGuide,
    required this.onExportBackup,
    required this.onImportBackup,
  });

  final SettingsController controller;

  /// Invoked alongside the confirmation SnackBar when the test sound is sent.
  final VoidCallback? onTestNotification;

  /// Plays the per-phase completion chimes from the preview buttons.
  final SoundService? soundService;

  /// Re-opens the first-run onboarding guide.
  final VoidCallback onShowGuide;

  /// Copies the full local backup JSON to the clipboard.
  final VoidCallback onExportBackup;

  /// Decodes, validates, and atomically restores a pasted backup.
  final Future<BackupPayload> Function(String rawJson) onImportBackup;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        final TimerSettings settings = controller.settings;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: DefaultTabController(
              length: 3,
              child: Column(
                children: <Widget>[
                  const TabBar(
                    tabs: <Widget>[
                      Tab(text: 'Timer'),
                      Tab(text: 'Notifications'),
                      Tab(text: 'Application'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: <Widget>[
                        _TimerTab(controller: controller, settings: settings),
                        _NotificationsTab(
                          controller: controller,
                          settings: settings,
                          onTestNotification: onTestNotification,
                          soundService: soundService,
                        ),
                        _ApplicationTab(
                          controller: controller,
                          settings: settings,
                          onShowGuide: onShowGuide,
                          onExportBackup: onExportBackup,
                          onImportBackup: onImportBackup,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 2,
        ),
      ),
    );
  }
}

class _TimerTab extends StatelessWidget {
  const _TimerTab({required this.controller, required this.settings});

  final SettingsController controller;
  final TimerSettings settings;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        const _SectionTitle('SCHEMES'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final TimerScheme scheme in TimerScheme.presets)
              ChoiceChip(
                label: Text(
                  '${scheme.id} · ${scheme.pomodoroMinutes}/'
                  '${scheme.shortBreakMinutes}/${scheme.longBreakMinutes}/'
                  '${scheme.longBreakDelay}',
                ),
                selected: controller.activeSchemeId == scheme.id,
                onSelected: (_) => controller.applyScheme(scheme),
              ),
          ],
        ),
        const SizedBox(height: 24),
        _StepperRow(
          label: 'Pomodoro duration',
          value: '${settings.pomodoroMinutes} min',
          onDecrement: () => controller.updateDurations(
            pomodoroMinutes: settings.pomodoroMinutes - 1,
          ),
          onIncrement: () => controller.updateDurations(
            pomodoroMinutes: settings.pomodoroMinutes + 1,
          ),
        ),
        _StepperRow(
          label: 'Short break duration',
          value: '${settings.shortBreakMinutes} min',
          onDecrement: () => controller.updateDurations(
            shortBreakMinutes: settings.shortBreakMinutes - 1,
          ),
          onIncrement: () => controller.updateDurations(
            shortBreakMinutes: settings.shortBreakMinutes + 1,
          ),
        ),
        _StepperRow(
          label: 'Long break duration',
          value: '${settings.longBreakMinutes} min',
          onDecrement: () => controller.updateDurations(
            longBreakMinutes: settings.longBreakMinutes - 1,
          ),
          onIncrement: () => controller.updateDurations(
            longBreakMinutes: settings.longBreakMinutes + 1,
          ),
        ),
        _StepperRow(
          label: 'Long break delay',
          value: '${settings.longBreakDelay} pomodoros',
          onDecrement: () => controller.updateDurations(
            longBreakDelay: settings.longBreakDelay - 1,
          ),
          onIncrement: () => controller.updateDurations(
            longBreakDelay: settings.longBreakDelay + 1,
          ),
        ),
        _StepperRow(
          label: 'Daily Goal',
          value: '${settings.dailyGoal} pomodoros',
          onDecrement: () => controller.updateDurations(
            dailyGoal: settings.dailyGoal - 1,
          ),
          onIncrement: () => controller.updateDurations(
            dailyGoal: settings.dailyGoal + 1,
          ),
        ),
        const Divider(height: 32),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Auto start pomodoros'),
          value: settings.autoStartPomodoros,
          onChanged: (bool value) => controller.updateSettings(
            settings.copyWith(autoStartPomodoros: value),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Auto start breaks'),
          value: settings.autoStartBreaks,
          onChanged: (bool value) => controller.updateSettings(
            settings.copyWith(autoStartBreaks: value),
          ),
        ),
      ],
    );
  }
}

class _NotificationsTab extends StatelessWidget {
  const _NotificationsTab({
    required this.controller,
    required this.settings,
    this.onTestNotification,
    this.soundService,
  });

  final SettingsController controller;
  final TimerSettings settings;
  final VoidCallback? onTestNotification;

  /// Optional so widget tests can render the tab without an audio backend.
  final SoundService? soundService;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        const _SectionTitle('SOUND'),
        Row(
          children: <Widget>[
            const Text('Volume'),
            Expanded(
              child: Slider(
                value: settings.volume,
                min: 0.0,
                max: 1.0,
                divisions: 20,
                label: '${(settings.volume * 100).round()}%',
                onChanged: (double value) => controller.updateSettings(
                  settings.copyWith(volume: value),
                ),
              ),
            ),
            SizedBox(
              width: 48,
              child: Text(
                '${(settings.volume * 100).round()}%',
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton(
                key: const Key('preview_focus_chime'),
                onPressed: () =>
                    soundService?.playFocusComplete(settings.volume),
                child: const Text('Preview focus chime'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                key: const Key('preview_break_chime'),
                onPressed: () =>
                    soundService?.playBreakOver(settings.volume),
                child: const Text('Preview break chime'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Play alarm sound'),
          value: settings.playAlarmSound,
          onChanged: (bool value) => controller.updateSettings(
            settings.copyWith(playAlarmSound: value),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Play ticking sound'),
          value: settings.playTickingSound,
          onChanged: (bool value) => controller.updateSettings(
            settings.copyWith(playTickingSound: value),
          ),
        ),
        SwitchListTile(
          key: const Key('ambient_noise_switch'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Play brown noise during focus'),
          value: settings.playAmbientNoise,
          onChanged: (bool value) => controller.setPlayAmbientNoise(value),
        ),
        Row(
          key: const Key('ambient_volume_slider'),
          children: <Widget>[
            // Compact caption: keeps the slider track wide enough for
            // precise pointer drags on narrow rows.
            const Text(
              'Ambient volume',
              style: TextStyle(fontSize: 12),
            ),
            Expanded(
              child: Slider(
                value: settings.ambientVolume,
                min: 0.0,
                max: 1.0,
                divisions: 20,
                label: '${(settings.ambientVolume * 100).round()}%',
                onChanged: settings.playAmbientNoise
                    ? (double value) => controller.setAmbientVolume(value)
                    : null,
              ),
            ),
            SizedBox(
              width: 48,
              child: Text(
                '${(settings.ambientVolume * 100).round()}%',
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Notify when 1 minute left'),
          value: settings.notifyOneMinuteLeft,
          onChanged: (bool value) => controller.updateSettings(
            settings.copyWith(notifyOneMinuteLeft: value),
          ),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: () {
              onTestNotification?.call();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Pomodoro test notification')),
              );
            },
            child: const Text('Send test notification'),
          ),
        ),
      ],
    );
  }
}

class _ApplicationTab extends StatelessWidget {
  const _ApplicationTab({
    required this.controller,
    required this.settings,
    required this.onShowGuide,
    required this.onExportBackup,
    required this.onImportBackup,
  });

  final SettingsController controller;
  final TimerSettings settings;
  final VoidCallback onShowGuide;
  final VoidCallback onExportBackup;
  final Future<BackupPayload> Function(String rawJson) onImportBackup;

  /// `0` -> `12:00 AM`, `13` -> `1:00 PM`, and so on.
  static String _formatHour(int hour24) {
    final bool isAfternoon = hour24 >= 12;
    final int hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    return '$hour12:00 ${isAfternoon ? 'PM' : 'AM'}';
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        const _SectionTitle('APPEARANCE'),
        Row(
          children: <Widget>[
            const Text('Color Theme'),
            const Spacer(),
            SegmentedButton<ThemePreference>(
              segments: const <ButtonSegment<ThemePreference>>[
                ButtonSegment<ThemePreference>(
                  value: ThemePreference.light,
                  label: Text('Light'),
                ),
                ButtonSegment<ThemePreference>(
                  value: ThemePreference.dark,
                  label: Text('Dark'),
                ),
                ButtonSegment<ThemePreference>(
                  value: ThemePreference.system,
                  label: Text('System'),
                ),
              ],
              selected: <ThemePreference>{settings.themePreference},
              onSelectionChanged: (Set<ThemePreference> selection) =>
                  controller.updateThemePreference(selection.first),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const _SectionTitle('DAY'),
        Row(
          children: <Widget>[
            const Text('New day starts at'),
            const Spacer(),
            DropdownButton<int>(
              value: settings.dayStartHour,
              underline: const SizedBox.shrink(),
              onChanged: (int? value) {
                if (value != null) {
                  controller.updateDayStartHour(value);
                }
              },
              items: List<DropdownMenuItem<int>>.generate(
                24,
                (int hour) => DropdownMenuItem<int>(
                  value: hour,
                  child: Text(_formatHour(hour)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        // Changing this hour re-buckets previously recorded sessions, so the
        // retroactive effect is stated rather than left as a surprise.
        Text(
          'Sets when your daily count resets. Past stats regroup to match.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 24),
        const _SectionTitle('MINI MODE'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Always on top in Mini Mode'),
          value: settings.miniModeAlwaysOnTop,
          onChanged: controller.updateMiniModeAlwaysOnTop,
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<CloseBehavior>(
          initialValue: settings.closeBehavior,
          decoration: const InputDecoration(labelText: 'When closing window'),
          items: const <DropdownMenuItem<CloseBehavior>>[
            DropdownMenuItem<CloseBehavior>(
              value: CloseBehavior.ask,
              child: Text('Ask'),
            ),
            DropdownMenuItem<CloseBehavior>(
              value: CloseBehavior.minimizeToTray,
              child: Text('Minimize to tray'),
            ),
            DropdownMenuItem<CloseBehavior>(
              value: CloseBehavior.quit,
              child: Text('Quit'),
            ),
          ],
          onChanged: (CloseBehavior? value) {
            if (value != null) {
              controller.updateCloseBehavior(value);
            }
          },
        ),
        const SizedBox(height: 24),
        const _SectionTitle('CATEGORIES'),
        _CategoriesSection(controller: controller),
        const SizedBox(height: 24),
        const _SectionTitle('TASKS'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Clear DONE history once per day'),
          value: settings.clearDoneDaily,
          onChanged: (bool value) => controller.updateSettings(
            settings.copyWith(clearDoneDaily: value),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Add new tasks to the top'),
          value: settings.addNewTasksToTop,
          onChanged: (bool value) => controller.updateSettings(
            settings.copyWith(addNewTasksToTop: value),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Remove a task from TODO when Pomodoro is complete'),
          value: settings.removeCompletedFromTodo,
          onChanged: (bool value) => controller.updateSettings(
            settings.copyWith(removeCompletedFromTodo: value),
          ),
        ),
        const SizedBox(height: 24),
        const _SectionTitle('DATA & BACKUP'),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            key: const ValueKey<String>('export_backup_button'),
            onPressed: onExportBackup,
            child: const Text('Export backup JSON'),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            key: const ValueKey<String>('import_backup_button'),
            onPressed: () => _showImportBackupDialog(context),
            child: const Text('Import backup JSON'),
          ),
        ),
        const Divider(height: 32),
        const _SectionTitle('HELP'),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            key: const ValueKey<String>('show_guide_button'),
            onPressed: onShowGuide,
            child: const Text('Show first-run guide'),
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: controller.resetToDefaults,
            child: const Text('Reset to defaults'),
          ),
        ),
      ],
    );
  }

  Future<void> _showImportBackupDialog(BuildContext context) async {
    final BackupPayload? restored = await showDialog<BackupPayload>(
      context: context,
      builder: (BuildContext context) =>
          _ImportBackupDialog(onImport: onImportBackup),
    );
    if (restored == null || !context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Restored ${restored.tasks.length} tasks and '
          '${restored.sessions.length} sessions',
        ),
      ),
    );
  }
}

/// Category management for the Application tab: color-dotted chips with
/// delete actions, plus a compact add row with palette swatches.
class _CategoriesSection extends StatefulWidget {
  const _CategoriesSection({required this.controller});

  final SettingsController controller;

  @override
  State<_CategoriesSection> createState() => _CategoriesSectionState();
}

class _CategoriesSectionState extends State<_CategoriesSection> {
  final TextEditingController _nameController = TextEditingController();
  int _selectedColor = FocusCategory.palette.first;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _add() {
    widget.controller.addCategory(
      name: _nameController.text,
      colorValue: _selectedColor,
    );
    _nameController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final List<FocusCategory> categories =
        widget.controller.settings.categories;
    final bool canDelete = categories.length > 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final FocusCategory category in categories)
              Chip(
                avatar: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Color(category.colorValue),
                    shape: BoxShape.circle,
                  ),
                ),
                label: Text(category.name),
                onDeleted:
                    canDelete ? () => widget.controller.deleteCategory(category.id) : null,
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  hintText: 'New category',
                  isDense: true,
                ),
                onSubmitted: (_) => _add(),
              ),
            ),
            const SizedBox(width: 12),
            for (final int color in FocusCategory.palette)
              GestureDetector(
                onTap: () => setState(() => _selectedColor = color),
                child: Container(
                  width: 22,
                  height: 22,
                  margin: const EdgeInsets.only(left: 4),
                  decoration: BoxDecoration(
                    color: Color(color),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _selectedColor == color
                          ? Theme.of(context).colorScheme.onSurface
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
              ),
            IconButton(
              onPressed: _add,
              tooltip: 'Add category',
              icon: const Icon(Icons.add),
            ),
          ],
        ),
      ],
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.value,
    required this.onDecrement,
    required this.onIncrement,
  });

  final String label;
  final String value;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(child: Text(label)),
        IconButton(
          onPressed: onDecrement,
          tooltip: 'Decrease $label',
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 120,
          child: Text(value, textAlign: TextAlign.center),
        ),
        IconButton(
          onPressed: onIncrement,
          tooltip: 'Increase $label',
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

/// Paste-and-validate backup import dialog. Shows an inline error and stays
/// open on [BackupFormatException]; pops with the restored payload on success.
class _ImportBackupDialog extends StatefulWidget {
  const _ImportBackupDialog({required this.onImport});

  final Future<BackupPayload> Function(String rawJson) onImport;

  @override
  State<_ImportBackupDialog> createState() => _ImportBackupDialogState();
}

class _ImportBackupDialogState extends State<_ImportBackupDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final BackupPayload payload = await widget.onImport(_controller.text);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(payload);
    } on BackupFormatException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error.message;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'Import failed. Please try again.';
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Import backup JSON'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Importing replaces your current settings, tasks, and session '
              'history.',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey<String>('import_backup_field'),
              controller: _controller,
              maxLines: 8,
              decoration: const InputDecoration(
                hintText: 'Paste backup JSON here...',
              ),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _error!,
                key: const ValueKey<String>('import_backup_error'),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          key: const ValueKey<String>('import_backup_confirm'),
          onPressed: _busy ? null : _restore,
          child: const Text('Restore'),
        ),
      ],
    );
  }
}
