import 'package:flutter/widgets.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_tracker/services/desktop_window_service.dart';

void main() {
  group('DesktopWindowService', () {
    test('setBackdropColor is a clean no-op when disabled', () async {
      final DesktopWindowService service =
          DesktopWindowService(enabled: false);
      // Must not touch the platform channel and must not throw.
      await service.setBackdropColor(const Color(0xFF1A1111));
    });
  });
}
