// ignore_for_file: deprecated_member_use
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kIsWeb, visibleForTesting;
import 'package:flutter/widgets.dart' show VoidCallback;
import 'package:tray_manager/legacy.dart';

import '../models/timer_models.dart';

/// System tray service for desktop platforms.
///
/// Provides a system tray icon with countdown tooltip and context menu.
class TrayService with TrayListener {
  TrayService({this.enabled = true});

  /// When false, the service never touches the platform (used by tests).
  final bool enabled;

  bool get isSupported =>
      enabled && !kIsWeb && (TargetPlatform.windows == defaultTargetPlatform || TargetPlatform.linux == defaultTargetPlatform || TargetPlatform.macOS == defaultTargetPlatform);

  VoidCallback? _onShowWindow;
  VoidCallback? _onToggleStartPause;
  VoidCallback? _onStop;
  VoidCallback? _onSkip;
  VoidCallback? _onToggleMiniMode;
  VoidCallback? _onQuit;
  String? _lastTooltip;
  TimerRunState? _lastRunState;
  TimerPhase? _lastPhase;

  Future<void> initialize({
    required VoidCallback onShowWindow,
    required VoidCallback onToggleStartPause,
    required VoidCallback onStop,
    required VoidCallback onSkip,
    required VoidCallback onToggleMiniMode,
    required VoidCallback onQuit,
  }) async {
    if (!isSupported) {
      return;
    }
    try {
      _onShowWindow = onShowWindow;
      _onToggleStartPause = onToggleStartPause;
      _onStop = onStop;
      _onSkip = onSkip;
      _onToggleMiniMode = onToggleMiniMode;
      _onQuit = onQuit;

      final String iconPath = defaultTargetPlatform == TargetPlatform.windows
          ? 'assets/icons/tray_icon.ico'
          : 'assets/icons/tray_icon.png';
      await trayManager.setIcon(iconPath);
      await trayManager.setToolTip('Pomodoro Tracker');
      _lastTooltip = 'Pomodoro Tracker';
      await _rebuildMenu(TimerRunState.idle, TimerPhase.pomodoro);
      trayManager.addListener(this);
    } catch (e) {
      debugPrint('TrayService.initialize error: $e');
    }
  }

  /// Tooltip shown while a phase is active: `MM:SS · <phase label>`.
  /// Idle shows the app name only.
  static String trayTooltip(String compactTime, TimerPhase phase) {
    switch (phase) {
      case TimerPhase.pomodoro:
        return '$compactTime · Focus';
      case TimerPhase.shortBreak:
        return '$compactTime · Short Break';
      case TimerPhase.longBreak:
        return '$compactTime · Long Break';
    }
  }

  /// Builds the tray context menu for the given state. Exposed for tests so
  /// menu contents can be asserted without a platform tray.
  @visibleForTesting
  static List<MenuItem> buildMenuItems(TimerRunState runState, TimerPhase phase) {
    final String toggleLabel;
    if (runState == TimerRunState.running) {
      toggleLabel = 'Pause';
    } else if (runState == TimerRunState.paused) {
      toggleLabel = 'Resume';
    } else {
      toggleLabel = 'Start';
    }

    return <MenuItem>[
      MenuItem(key: 'show', label: 'Show Window'),
      MenuItem.separator(),
      MenuItem(key: 'toggle', label: toggleLabel),
      MenuItem(key: 'stop', label: 'Stop'),
      MenuItem(key: 'skip', label: 'Skip Phase'),
      MenuItem(key: 'mini', label: 'Mini Mode'),
      MenuItem.separator(),
      MenuItem(key: 'quit', label: 'Quit'),
    ];
  }

  Future<void> updateState({
    required String tooltip,
    required TimerRunState runState,
    required TimerPhase phase,
  }) async {
    if (!isSupported) {
      return;
    }
    try {
      if (tooltip != _lastTooltip) {
        await trayManager.setToolTip(tooltip);
        _lastTooltip = tooltip;
      }

      if (runState != _lastRunState || phase != _lastPhase) {
        await _rebuildMenu(runState, phase);
      }
    } catch (e) {
      debugPrint('TrayService.updateState error: $e');
    }
  }

  Future<void> _rebuildMenu(TimerRunState runState, TimerPhase phase) async {
    _lastRunState = runState;
    _lastPhase = phase;

    await trayManager.setContextMenu(Menu(items: buildMenuItems(runState, phase)));
  }

  @override
  void onTrayIconMouseDown() {
    _onShowWindow?.call();
  }

  @override
  void onTrayIconRightMouseDown() {
    trayManager.popUpContextMenu();
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'show':
        _onShowWindow?.call();
      case 'toggle':
        _onToggleStartPause?.call();
      case 'stop':
        _onStop?.call();
      case 'skip':
        _onSkip?.call();
      case 'mini':
        _onToggleMiniMode?.call();
      case 'quit':
        _onQuit?.call();
    }
  }

  Future<void> dispose() async {
    if (!isSupported) {
      return;
    }
    try {
      trayManager.removeListener(this);
      await trayManager.destroy();
    } catch (_) {
      // Ignore.
    }
  }
}
