import 'package:flutter_test/flutter_test.dart';

import 'package:pomodoro_tracker/services/desktop_notification_service.dart';

void main() {
  group('DesktopNotificationService', () {
    test(
      'disabled service is unsupported and never touches channels',
      () async {
        final DesktopNotificationService service = DesktopNotificationService(
          enabled: false,
        );

        expect(service.isSupported, isFalse);

        // Both entry points must complete cleanly without platform channels.
        await service.initialize(onNotificationClick: () {});
        await service.show(title: 'Test', body: 'Body');
      },
    );

    test(
      'disabled service tolerates initialize and show without callbacks',
      () async {
        final DesktopNotificationService service = DesktopNotificationService(
          enabled: false,
        );

        await service.initialize();
        await service.show(title: 'Test', body: 'Body');
        await service.show(title: 'Other', body: 'Other body');

        expect(service.isSupported, isFalse);
      },
    );
  });
}
