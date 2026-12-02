import 'package:flutter/foundation.dart' show kIsWeb, TargetPlatform, defaultTargetPlatform;
import 'package:flutter/widgets.dart' show VoidCallback;

import '../models/timer_models.dart';

/// System tray service for desktop platforms.
///
/// Provides a system tray icon with countdown tooltip and context menu.
class TrayService {
  TrayService({this.enabled = true});

  /// When false, the service never touches the platform (used by tests).
  final bool enabled;

  bool get isSupported =>
      enabled && !kIsWeb && (TargetPlatform.windows == defaultTargetPlatform || TargetPlatform.linux == defaultTargetPlatform || TargetPlatform.macOS == defaultTargetPlatform);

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
    // Initialize tray icon
    // No-op for now - platform-specific implementation would go here
  }

  Future<void> updateState({
    required String tooltip,
    required TimerRunState runState,
    required TimerPhase phase,
  }) async {
    if (!isSupported) {
      return;
    }
    // Update tray tooltip
    // No-op for now - platform-specific implementation would go here
  }

  Future<void> dispose() async {
    if (!isSupported) {
      return;
    }
    // Dispose tray
    // No-op for now - platform-specific implementation would go here
  }
}
