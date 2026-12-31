// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show
        Clipboard,
        ClipboardData,
        HardwareKeyboard,
        KeyDownEvent,
        KeyEvent,
        LogicalKeyboardKey;
import 'package:window_manager/legacy.dart';

import 'models/timer_models.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/stats_screen.dart';
import 'services/backup_service.dart';
import 'services/desktop_notification_service.dart';
import 'services/desktop_window_service.dart';
import 'services/local_storage_service.dart';
import 'services/sound_service.dart';
import 'services/tray_service.dart';
import 'state/settings_controller.dart';
import 'state/stats_controller.dart';
import 'state/task_controller.dart';
import 'state/timer_controller.dart';
import 'theme/app_theme.dart';
import 'widgets/first_run_guide.dart';
import 'widgets/mini_timer_view.dart';

/// Which close action the user picked in the "ask" dialog.
enum _CloseChoice { minimize, quit }

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PomodoroTrackerApp());
}

/// Root application widget owning all local controllers and themes.
class PomodoroTrackerApp extends StatefulWidget {
  const PomodoroTrackerApp({
    super.key,
    this.soundService,
    this.windowService,
    this.trayService,
    this.notificationService,
  });

  /// Optional injected sound service, primarily for tests that must avoid the
  /// platform audio channel. When null, the app creates and owns its own.
  final SoundService? soundService;

  /// Optional injected desktop window service (tests pass `enabled: false`).
  final DesktopWindowService? windowService;

  /// Optional injected tray service (tests pass `enabled: false`).
  final TrayService? trayService;

  /// Optional injected desktop notification service (tests pass
  /// `enabled: false` to stay isolated from platform channels).
  final DesktopNotificationService? notificationService;

  @override
  State<PomodoroTrackerApp> createState() => _PomodoroTrackerAppState();
}

class _PomodoroTrackerAppState extends State<PomodoroTrackerApp>
    with WindowListener, WidgetsBindingObserver {
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  late final LocalStorageService _storage;
  late final SoundService _soundService;
  late final DesktopWindowService _windowService;
  late final SettingsController _settingsController;
  late final TimerController _timerController;
  late final TaskController _taskController;
  late final StatsController _statsController;

  bool _ownsSoundService = false;
  bool _isMiniMode = false;
  bool _miniPinned = true;
  bool _miniCelebration = false;
  bool _isCloseDialogOpen = false;

  late final TrayService _trayService;
  late final DesktopNotificationService _notificationService;
  bool _ownsTrayService = false;

  Timer? _rolloverTicker;
  String? _lastLogicalDay;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    _storage = LocalStorageService();
    _soundService = widget.soundService ?? SoundService();
    _ownsSoundService = widget.soundService == null;
    _windowService = widget.windowService ?? DesktopWindowService();
    _settingsController = SettingsController(storage: _storage);
    _timerController = TimerController(settings: _settingsController.settings);
    _taskController = TaskController(storage: _storage);
    _statsController = StatsController(storage: _storage);
    _trayService = widget.trayService ?? TrayService();
    _ownsTrayService = widget.trayService == null;
    _notificationService =
        widget.notificationService ?? DesktopNotificationService();
    _miniPinned = _settingsController.settings.miniModeAlwaysOnTop;
    _taskController.syncSettings(_settingsController.settings);
    _statsController.syncSettings(_settingsController.settings);
    _timerController.onPhaseCompleted = _handlePhaseCompleted;
    _timerController.onOneMinuteLeft = _handleOneMinuteLeft;
    _timerController.onTickSecond = _handleTickSecond;
    _timerController.addListener(_updateWindowTitle);
    _timerController.addListener(_syncAmbientAudio);
    _taskController.addListener(_syncActiveTaskTitle);
    _settingsController.addListener(_syncSettings);
    _settingsController.addListener(_syncAmbientAudio);
    _syncActiveTaskTitle();
    _initTray();
    _initWindow();
    _notificationService.initialize(
      onNotificationClick: _windowService.showFromTray,
    );
    _hydrateAll();
    _rolloverTicker = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _checkDayRollover(),
    );
  }

  Future<void> _initTray() async {
    _trayService.initialize(
      onShowWindow: _windowService.showFromTray,
      onToggleStartPause: _handleTrayToggleStartPause,
      onStop: _timerController.stop,
      onSkip: _timerController.skipPhase,
      onToggleMiniMode: _toggleMiniMode,
      onQuit: _handleTrayQuit,
    );
  }

  void _handleTrayToggleStartPause() {
    final TimerRunState runState = _timerController.runState;
    final TimerPhase phase = _timerController.phase;

    if (runState == TimerRunState.running && phase == TimerPhase.pomodoro) {
      _timerController.pause();
    } else if (runState == TimerRunState.paused) {
      _timerController.resume();
    } else if (runState == TimerRunState.idle) {
      _timerController.start();
    }
  }

  Future<void> _handleTrayQuit() async {
    await _windowService.showFromTray();
    await _maybeQuit();
  }

  Future<void> _initWindow() async {
    await _windowService.initialize(listener: this);
    _updateWindowTitle();
    _syncBackdrop();
  }

  /// Pushes the resolved scaffold color to the runner's parent window so the
  /// resize gutter exposed during interactive drags matches the app
  /// background (no black/white flash). Called on init, on every settings
  /// change, and whenever the OS brightness changes under ThemeMode.system.
  void _syncBackdrop() {
    final bool useDark = switch (_themeMode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
            Brightness.dark,
    };
    final Color color = useDark
        ? AppTheme.dark().scaffoldBackgroundColor
        : AppTheme.light().scaffoldBackgroundColor;
    _windowService.setBackdropColor(color);
  }

  void _updateWindowTitle() {
    final TimerController timer = _timerController;
    final bool active =
        timer.runState == TimerRunState.running ||
        timer.runState == TimerRunState.paused;
    final String title = active
        ? '${timer.formattedTime.replaceAll(' ', '')} · Pomodoro Tracker'
        : 'Pomodoro Tracker';
    _windowService.setTitle(title);
    _trayService.updateState(
      tooltip: active
          ? TrayService.trayTooltip(
              timer.formattedTime.replaceAll(' ', ''),
              timer.phase,
            )
          : 'Pomodoro Tracker',
      runState: timer.runState,
      phase: timer.phase,
    );
  }

  Future<void> _hydrateAll() async {
    await _settingsController.hydrate();
    await _taskController.hydrate();
    await _statsController.hydrate();
    if (!mounted) {
      return;
    }
    _timerController.updateSettings(_settingsController.settings);
    _taskController.syncSettings(_settingsController.settings);
    _statsController.syncSettings(_settingsController.settings);
    _timerController.setActiveTaskTitle(_taskController.activeTask?.title);
    _miniPinned = _settingsController.settings.miniModeAlwaysOnTop;
    _lastLogicalDay = await _storage.loadLastLogicalDay();
    await _checkDayRollover();
    if (!mounted) {
      return;
    }
    if (!_settingsController.onboardingSeen) {
      unawaited(showFirstRunGuide());
    }
  }

  /// Shows the three-step first-run guide and marks it seen when the user
  /// completes or skips it. Safe to call repeatedly (Settings re-open).
  Future<void> showFirstRunGuide() async {
    final BuildContext? dialogContext = _navigatorKey.currentContext;
    if (dialogContext == null || !dialogContext.mounted) {
      return;
    }
    await showDialog<void>(
      context: dialogContext,
      barrierDismissible: false,
      builder: (BuildContext context) => FirstRunGuideDialog(
        onFinished: () => Navigator.of(context).pop(),
      ),
    );
    await _settingsController.setOnboardingSeen(true);
  }

  /// Rolls counters over once the logical day changes, never interrupting an
  /// active session (that is retried on the next tick or app resume).
  Future<void> _checkDayRollover({DateTime? now}) async {
    if (!mounted) {
      return;
    }
    final String currentKey = logicalDayKey(
      now ?? DateTime.now(),
      _settingsController.settings.dayStartHour,
    );
    final String? previousKey = _lastLogicalDay;
    if (previousKey == null) {
      _lastLogicalDay = currentKey;
      await _storage.saveLastLogicalDay(currentKey);
      return;
    }
    if (previousKey == currentKey) {
      return;
    }
    if (_timerController.runState != TimerRunState.idle) {
      return;
    }
    _timerController.resetDailyCycle();
    if (_settingsController.settings.clearDoneDaily) {
      _taskController.clearCompletedTasks();
    }
    _lastLogicalDay = currentKey;
    await _storage.saveLastLogicalDay(currentKey);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _timerController.syncWithClock();
      _checkDayRollover();
    }
  }

  @override
  void didChangePlatformBrightness() {
    _syncBackdrop();
  }

  @override
  void dispose() {
    _rolloverTicker?.cancel();
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    WidgetsBinding.instance.removeObserver(this);
    _timerController.removeListener(_updateWindowTitle);
    _timerController.removeListener(_syncAmbientAudio);
    _settingsController.removeListener(_syncSettings);
    _settingsController.removeListener(_syncAmbientAudio);
    _taskController.removeListener(_syncActiveTaskTitle);
    _soundService.stopAmbientNoise();
    if (_ownsSoundService) {
      _soundService.dispose();
    }
    if (_ownsTrayService) {
      _trayService.dispose();
    }
    _statsController.dispose();
    _settingsController.dispose();
    _taskController.dispose();
    _timerController.dispose();
    super.dispose();
  }

  void _toggleMiniMode() {
    final bool entering = !_isMiniMode;
    setState(() {
      _isMiniMode = entering;
      _miniCelebration = false;
    });
    if (entering) {
      _windowService.enterMiniMode(alwaysOnTop: _miniPinned);
    } else {
      _windowService.exitMiniMode();
    }
  }

  /// Desktop keyboard shortcuts: Space start/pause/resume, S skip phase,
  /// M toggle Mini Mode, 1/2/3 jump to a phase, Esc dismiss the celebration
  /// or stop the timer.
  /// Strictly guarded: never fires while an [EditableText] has focus, a
  /// modal/dialog route is open, or a modifier key is held.
  bool _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) {
      return false;
    }
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return false;
    }
    if (_isCloseDialogOpen || (_navigatorKey.currentState?.canPop() ?? false)) {
      return false;
    }
    final BuildContext? focusCtx = FocusManager.instance.primaryFocus?.context;
    if (focusCtx != null &&
        (focusCtx.widget is EditableText ||
            focusCtx.findAncestorWidgetOfExactType<EditableText>() != null)) {
      return false;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.space:
        _handleTrayToggleStartPause();
        return true;
      case LogicalKeyboardKey.keyS:
        _timerController.skipPhase();
        return true;
      case LogicalKeyboardKey.keyM:
        _toggleMiniMode();
        return true;
      case LogicalKeyboardKey.digit1:
        _timerController.selectPhase(TimerPhase.pomodoro);
        return true;
      case LogicalKeyboardKey.digit2:
        _timerController.selectPhase(TimerPhase.shortBreak);
        return true;
      case LogicalKeyboardKey.digit3:
        _timerController.selectPhase(TimerPhase.longBreak);
        return true;
      case LogicalKeyboardKey.escape:
        if (_miniCelebration) {
          setState(() => _miniCelebration = false);
          return true;
        }
        if (_timerController.runState != TimerRunState.idle) {
          _timerController.stop();
          return true;
        }
        return false;
      default:
        return false;
    }
  }

  void _toggleMiniPin() {
    setState(() => _miniPinned = !_miniPinned);
    _windowService.setAlwaysOnTop(_miniPinned);
    _settingsController.updateMiniModeAlwaysOnTop(_miniPinned);
  }

  @override
  void onWindowClose() {
    _handleWindowClose();
  }

  Future<void> _handleWindowClose() async {
    if (!mounted) {
      return;
    }
    final CloseBehavior behavior = _settingsController.settings.closeBehavior;
    if (behavior == CloseBehavior.minimizeToTray) {
      await _windowService.hideToTray();
      return;
    }
    if (behavior == CloseBehavior.quit) {
      await _maybeQuit();
      return;
    }
    if (_isCloseDialogOpen) {
      return;
    }
    _isCloseDialogOpen = true;
    final BuildContext? dialogContext = _navigatorKey.currentContext;
    if (dialogContext == null || !dialogContext.mounted) {
      _isCloseDialogOpen = false;
      return;
    }
    bool doNotAsk = false;
    final _CloseChoice? choice = await showDialog<_CloseChoice>(
      context: dialogContext,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              title: const Text('Close Pomodoro Tracker?'),
              content: Row(
                children: <Widget>[
                  Checkbox(
                    value: doNotAsk,
                    onChanged: (bool? value) =>
                        setDialogState(() => doNotAsk = value ?? false),
                  ),
                  const Expanded(child: Text('Do not ask again')),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () =>
                      Navigator.of(context).pop(_CloseChoice.minimize),
                  child: const Text('Minimize to Tray'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(_CloseChoice.quit),
                  child: const Text('Quit'),
                ),
              ],
            );
          },
        );
      },
    );
    _isCloseDialogOpen = false;
    if (choice == null) {
      return;
    }
    if (doNotAsk) {
      _settingsController.updateCloseBehavior(
        choice == _CloseChoice.minimize
            ? CloseBehavior.minimizeToTray
            : CloseBehavior.quit,
      );
    }
    if (choice == _CloseChoice.minimize) {
      await _windowService.hideToTray();
    } else {
      await _maybeQuit();
    }
  }

  Future<void> _maybeQuit() async {
    final TimerController timer = _timerController;
    final bool runningPomodoro =
        timer.phase == TimerPhase.pomodoro &&
        (timer.runState == TimerRunState.running ||
            timer.runState == TimerRunState.paused);
    if (runningPomodoro) {
      final BuildContext? dialogContext = _navigatorKey.currentContext;
      if (dialogContext == null || !dialogContext.mounted) {
        return;
      }
      final bool? confirmed = await showDialog<bool>(
        context: dialogContext,
        builder: (BuildContext context) => AlertDialog(
          title: const Text('Quit?'),
          content: const Text(
            'A Pomodoro is currently running. Quit and discard this Pomodoro?',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Quit'),
            ),
          ],
        ),
      );
      if (confirmed != true) {
        return;
      }
    }
    await _windowService.forceClose();
  }

  void _showBanner(String message) {
    try {
      _messengerKey.currentState?.showSnackBar(
        SnackBar(content: Text(message)),
      );
    } catch (_) {
      // No ScaffoldMessenger available (e.g. Mini Mode): ignore.
    }
  }

  void _handlePhaseCompleted(TimerPhase phase, int durationMinutes) {
    final activeTask = _taskController.activeTask;
    final bool hadActiveTask = activeTask != null;
    _statsController.recordSession(
      phase: phase,
      durationMinutes: durationMinutes,
      taskId: activeTask?.id,
      taskTitle: activeTask?.title,
      categoryId: activeTask?.categoryId,
    );
    if (phase == TimerPhase.pomodoro) {
      _taskController.recordCompletedPomodoroOnActiveTask();
    }
    _rollLogicalDayAtBoundary(phase);

    final bool allTasksCompleted =
        hadActiveTask && _taskController.activeTask == null;

    // Finished the last queued task (or ran with an empty TODO): reset to a
    // single-shot Pomodoro instead of looping into another phase.
    if (allTasksCompleted || !hadActiveTask) {
      _timerController.selectPhase(TimerPhase.pomodoro);
    }

    // Native OS toasts fire even when the alarm sound is muted so that
    // background users still get a visual cue outside the app window.
    if (allTasksCompleted) {
      _notificationService.show(
        title: 'Pomodoro Tracker',
        body: 'All tasks complete! Take a well-earned break.',
      );
    } else if (!hadActiveTask) {
      _notificationService.show(
        title: 'Pomodoro Tracker',
        body: 'Timer complete!',
      );
    } else {
      _notificationService.show(
        title: 'Pomodoro Tracker',
        body: _phaseAnnouncement(phase),
      );
    }

    if (_settingsController.settings.playAlarmSound) {
      _soundService.playAlarm(_settingsController.settings.volume);
      if (allTasksCompleted && _isMiniMode) {
        setState(() => _miniCelebration = true);
      } else if (allTasksCompleted) {
        _showCompletionCelebration();
      } else if (!hadActiveTask) {
        _showBanner('Timer complete!');
      } else {
        _showBanner(_phaseAnnouncement(phase));
      }
    }
  }

  /// Rolls the daily counters when a session ended on a new logical day.
  ///
  /// `_checkDayRollover` waits for an idle timer, but an auto-start chain
  /// never exposes an idle state to its observers, so a session that crosses
  /// the configured day start would otherwise keep yesterday's counters for
  /// the rest of the streak. The phase boundary is the one moment that is
  /// always safe to roll on.
  void _rollLogicalDayAtBoundary(TimerPhase completedPhase) {
    final String? previousKey = _lastLogicalDay;
    if (previousKey == null) {
      return;
    }
    final String currentKey = logicalDayKey(
      DateTime.now(),
      _settingsController.settings.dayStartHour,
    );
    if (currentKey == previousKey) {
      return;
    }
    _timerController.resetDailyCycle(
      completedToday: completedPhase == TimerPhase.pomodoro ? 1 : 0,
      completedInCycle: null,
    );
    if (_settingsController.settings.clearDoneDaily) {
      _taskController.clearCompletedTasks();
    }
    _lastLogicalDay = currentKey;
    unawaited(_storage.saveLastLogicalDay(currentKey));
  }

  void _showCompletionCelebration() {
    final BuildContext? dialogContext = _navigatorKey.currentContext;
    if (dialogContext == null || !dialogContext.mounted) {
      _showBanner('All Tasks Complete!');
      return;
    }
    showDialog<void>(
      context: dialogContext,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('All Tasks Complete!'),
        content: const Text(
          'You finished every task in your TODO list. Take a well-earned break!',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _handleOneMinuteLeft() {
    if (_settingsController.settings.notifyOneMinuteLeft) {
      _soundService.playOneMinuteWarning(_settingsController.settings.volume);
      _showBanner('1 minute remaining');
      _notificationService.show(
        title: 'Pomodoro Tracker',
        body: '1 minute remaining',
      );
    }
  }

  void _handleTickSecond() {
    if (_settingsController.settings.playTickingSound) {
      _soundService.playTick(_settingsController.settings.volume);
    }
  }

  String _phaseAnnouncement(TimerPhase phase) {
    switch (phase) {
      case TimerPhase.pomodoro:
        return 'Pomodoro complete! Time for a break.';
      case TimerPhase.shortBreak:
        return 'Short break complete! Time to focus.';
      case TimerPhase.longBreak:
        return 'Long break complete! Time to focus.';
    }
  }

  void _testNotification() {
    _soundService.playAlarm(_settingsController.settings.volume);
    _notificationService.show(
      title: 'Pomodoro Tracker',
      body: 'Test notification — alerts are working!',
    );
  }

  /// Encodes the current settings, tasks, and sessions as a schema-v1
  /// backup JSON string (Settings > Application > DATA & BACKUP).
  String _exportBackupJson() {
    return BackupService.encode(
      settings: _settingsController.settings,
      tasks: _taskController.allTasks,
      sessions: _statsController.recentRecords,
    );
  }

  /// Copies the backup JSON to the clipboard and confirms via SnackBar.
  Future<void> _copyBackupToClipboard() async {
    await Clipboard.setData(ClipboardData(text: _exportBackupJson()));
    _showBanner('Backup JSON copied to clipboard');
  }

  /// Decodes and validates [rawJson] first so invalid input mutates zero
  /// state, then atomically restores settings, tasks, and sessions and
  /// re-syncs every controller against the restored settings.
  Future<BackupPayload> _importBackupJson(String rawJson) async {
    final BackupPayload payload = BackupService.decode(rawJson);
    _timerController.stop();
    await _settingsController.replaceSettings(payload.settings);
    await _taskController.replaceTasks(payload.tasks);
    await _statsController.replaceSessions(payload.sessions);
    _taskController.syncSettings(payload.settings);
    _timerController.updateSettings(payload.settings);
    _statsController.syncSettings(payload.settings);
    return payload;
  }

  void _syncActiveTaskTitle() {
    _timerController.setActiveTaskTitle(_taskController.activeTask?.title);
    _timerController.setHasPendingTasks(_taskController.activeTask != null);
  }

  void _syncSettings() {
    _timerController.updateSettings(_settingsController.settings);
    _taskController.syncSettings(_settingsController.settings);
    _statsController.syncSettings(_settingsController.settings);
    _syncBackdrop();
  }

  /// Starts or stops the ambient brown-noise loop to match the timer state.
  ///
  /// The ambience plays only during an active, running Pomodoro and stops on
  /// pause, stop, phase completion, or when the setting is disabled. It is
  /// idempotent, so it is safe to call from every timer and settings update.
  void _syncAmbientAudio() {
    final TimerSettings settings = _settingsController.settings;
    final bool shouldPlay =
        settings.playAmbientNoise &&
        _timerController.phase == TimerPhase.pomodoro &&
        _timerController.runState == TimerRunState.running;
    if (shouldPlay) {
      _soundService.startAmbientNoise(volume: settings.ambientVolume);
    } else {
      _soundService.stopAmbientNoise();
    }
  }

  ThemeMode get _themeMode {
    switch (_settingsController.settings.themePreference) {
      case ThemePreference.light:
        return ThemeMode.light;
      case ThemePreference.dark:
        return ThemeMode.dark;
      case ThemePreference.system:
        return ThemeMode.system;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _settingsController,
      builder: (BuildContext context, Widget? _) {
        return MaterialApp(
          title: 'Pomodoro Tracker',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: _messengerKey,
          navigatorKey: _navigatorKey,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: _themeMode,
          home: _isMiniMode
              ? MiniTimerView(
                  controller: _timerController,
                  taskController: _taskController,
                  isPinned: _miniPinned,
                  onTogglePin: _toggleMiniPin,
                  onExpand: _toggleMiniMode,
                  showCelebration: _miniCelebration,
                  onDismissCelebration: () =>
                      setState(() => _miniCelebration = false),
                )
              : AppShell(
                  settingsController: _settingsController,
                  timerController: _timerController,
                  taskController: _taskController,
                  statsController: _statsController,
                  onTestNotification: _testNotification,
                  onToggleMiniMode: _toggleMiniMode,
                  onShowGuide: showFirstRunGuide,
                  onExportBackup: _copyBackupToClipboard,
                  onImportBackup: _importBackupJson,
                ),
        );
      },
    );
  }
}

/// Root navigation shell holding the top app bar and the active section.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.settingsController,
    required this.timerController,
    required this.taskController,
    required this.statsController,
    required this.onTestNotification,
    required this.onToggleMiniMode,
    required this.onShowGuide,
    required this.onExportBackup,
    required this.onImportBackup,
  });

  final SettingsController settingsController;
  final TimerController timerController;
  final TaskController taskController;
  final StatsController statsController;
  final VoidCallback onTestNotification;
  final VoidCallback onToggleMiniMode;

  /// Re-opens the first-run guide from Settings > Application.
  final VoidCallback onShowGuide;

  /// Copies the full local backup JSON to the clipboard.
  final VoidCallback onExportBackup;

  /// Decodes, validates, and atomically restores a pasted backup.
  final Future<BackupPayload> Function(String rawJson) onImportBackup;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  void _selectSection(int index) {
    setState(() => _index = index);
  }

  Widget _buildBody() {
    switch (_index) {
      case 0:
        return HomeScreen(
          controller: widget.timerController,
          taskController: widget.taskController,
          categories: widget.settingsController.settings.categories,
          onToggleMiniMode: widget.onToggleMiniMode,
        );
      case 1:
        return StatsScreen(
          statsController: widget.statsController,
          dailyGoal: widget.settingsController.settings.dailyGoal,
          categories: widget.settingsController.settings.categories,
        );
      default:
        return SettingsScreen(
          controller: widget.settingsController,
          onTestNotification: widget.onTestNotification,
          onShowGuide: widget.onShowGuide,
          onExportBackup: widget.onExportBackup,
          onImportBackup: widget.onImportBackup,
        );
    }
  }

  /// Compact 48px top bar: wordmark with a subtle dot mark on the left,
  /// ghost nav buttons on the right. The only navigation in the app.
  Widget _buildTopBar(
    BuildContext context, {
    required AppPalette palette,
    required bool compact,
  }) {
    return Container(
      height: 48,
      color: palette.surface,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.focusAccent,
            ),
          ),
          // The wordmark is hidden on narrow (icon-nav) layouts so the nav
          // buttons always fit.
          if (!compact) ...<Widget>[
            const SizedBox(width: 10),
            Text(
              'Pomodoro Tracker',
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ],
          const Expanded(child: SizedBox()),
          if (compact)
            ...<Widget>[
              _NavIconButton(
                icon: Icons.timer_outlined,
                tooltip: 'Timer',
                selected: _index == 0,
                palette: palette,
                onTap: () => _selectSection(0),
              ),
              _NavIconButton(
                icon: Icons.bar_chart,
                tooltip: 'Stats',
                selected: _index == 1,
                palette: palette,
                onTap: () => _selectSection(1),
              ),
              _NavIconButton(
                icon: Icons.settings_outlined,
                tooltip: 'Settings',
                selected: _index == 2,
                palette: palette,
                onTap: () => _selectSection(2),
              ),
            ]
          else
            ...<Widget>[
              _NavTextButton(
                label: 'Timer',
                selected: _index == 0,
                palette: palette,
                onTap: () => _selectSection(0),
              ),
              _NavTextButton(
                label: 'Stats',
                selected: _index == 1,
                palette: palette,
                onTap: () => _selectSection(1),
              ),
              _NavTextButton(
                label: 'Settings',
                selected: _index == 2,
                palette: palette,
                onTap: () => _selectSection(2),
              ),
            ],
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final bool compact = MediaQuery.sizeOf(context).width < 480;
    return Scaffold(
      body: Column(
        children: <Widget>[
          _buildTopBar(context, palette: palette, compact: compact),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }
}

/// Ghost nav icon button for the compact (<480px) top bar.
class _NavIconButton extends StatelessWidget {
  const _NavIconButton({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      icon: Icon(
        icon,
        color: selected ? palette.textPrimary : palette.textSecondary,
      ),
      style: IconButton.styleFrom(
        backgroundColor: selected ? palette.surfaceRaised : null,
      ),
    );
  }
}

/// Ghost nav text button: borderless, raised hover/selected fill.
class _NavTextButton extends StatelessWidget {
  const _NavTextButton({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor:
            selected ? palette.textPrimary : palette.textSecondary,
        backgroundColor: selected ? palette.surfaceRaised : Colors.transparent,
        overlayColor: palette.surfaceRaised,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        minimumSize: const Size(0, 32),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.controlRadius),
        ),
      ),
      child: Text(label),
    );
  }
}
