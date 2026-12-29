import 'package:flutter/foundation.dart';
import 'package:local_notifier/local_notifier.dart';

/// Native desktop OS toast notifications (Windows / macOS / Linux).
///
/// Mirrors [TrayService]'s platform guard: on unsupported targets (including
/// web and test hosts where callers pass `enabled: false`) every call is a
/// silent no-op that never touches platform channels.
class DesktopNotificationService {
  DesktopNotificationService({this.enabled = true});

  /// When false the service is permanently disabled, e.g. in widget tests
  /// that must stay isolated from platform channels.
  final bool enabled;

  bool get isSupported =>
      enabled &&
      !kIsWeb &&
      (TargetPlatform.windows == defaultTargetPlatform ||
          TargetPlatform.linux == defaultTargetPlatform ||
          TargetPlatform.macOS == defaultTargetPlatform);

  bool _initialized = false;
  VoidCallback? _onNotificationClick;

  /// Prepares the local notifier backend. Safe to call repeatedly; only the
  /// first call on a supported target reaches the platform channel.
  Future<void> initialize({VoidCallback? onNotificationClick}) async {
    _onNotificationClick = onNotificationClick;
    if (!isSupported || _initialized) {
      return;
    }
    try {
      await localNotifier.setup(
        appName: 'Pomodoro Tracker',
        shortcutPolicy: ShortcutPolicy.requireCreate,
      );
      _initialized = true;
    } catch (e) {
      debugPrint('DesktopNotificationService.initialize error: $e');
    }
  }

  /// Shows one native toast notification. Clicking it invokes the callback
  /// registered in [initialize] (typically restoring the window from tray).
  Future<void> show({required String title, required String body}) async {
    if (!isSupported) {
      return;
    }
    try {
      if (!_initialized) {
        await initialize(onNotificationClick: _onNotificationClick);
      }
      final LocalNotification notification = LocalNotification(
        title: title,
        body: body,
      );
      notification.onClick = () => _onNotificationClick?.call();
      await notification.show();
    } catch (e) {
      debugPrint('DesktopNotificationService.show error: $e');
    }
  }
}
