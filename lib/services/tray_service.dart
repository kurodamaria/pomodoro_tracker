// ignore_for_file: deprecated_member_use
import 'package:flutter/foundation.dart' show TargetPlatform, debugPrint, defaultTargetPlatform, kIsWeb;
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
  VoidCallback? _onQuit;
  String? _lastTooltip;
  TimerRunState? _lastRunState;
  TimerPhase? _lastPhase;

  Future<void> initialize({
    required VoidCallback onShowWindow,
    required VoidCallback onToggleStartPause,
    required VoidCallback onStop,
    required VoidCallback onSkip,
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

    final String toggleLabel;
    if (runState == TimerRunState.running) {
      toggleLabel = 'Pause';
    } else if (runState == TimerRunState.paused) {
      toggleLabel = 'Resume';
    } else {
      toggleLabel = 'Start';
    }

    await trayManager.setContextMenu(
      Menu(items: <MenuItem>[
        MenuItem(key: 'show', label: 'Show Window'),
        MenuItem.separator(),
        MenuItem(key: 'toggle', label: toggleLabel),
        MenuItem(key: 'stop', label: 'Stop'),
        MenuItem(key: 'skip', label: 'Skip Phase'),
        MenuItem.separator(),
        MenuItem(key: 'quit', label: 'Quit'),
      ]),
    );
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
