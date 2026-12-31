// Brand-voice copy for completion and one-minute-left alerts.
//
// Single source of truth for both the native OS toast (via
// DesktopNotificationService) and the in-app banner (via `_showBanner`
// in `lib/main.dart`), so the wording can never drift apart between the
// two channels. Kept as pure top-level functions so unit tests can
// exercise the exact strings without booting Flutter.

/// A notification title/body pair.
class NotificationCopy {
  const NotificationCopy({required this.title, required this.body});

  final String title;
  final String body;
}

/// Trims [title] to 32 characters, appending '…' when it was trimmed.
String ellipsizedTaskTitle(String title) {
  return title.length <= 32 ? title : '${title.substring(0, 32)}…';
}

/// A focus (Pomodoro) session finished.
///
/// [taskTitle] is the task that was active during the session, when any;
/// its name is echoed back (ellipsized) so the log feels personal.
NotificationCopy pomodoroCompletedCopy({String? taskTitle}) {
  final String? title = taskTitle;
  if (title == null || title.isEmpty) {
    return const NotificationCopy(
      title: 'Focus logged',
      body: 'Session banked — take a well-earned break.',
    );
  }
  return NotificationCopy(
    title: 'Focus logged',
    body: '"${ellipsizedTaskTitle(title)}" banked — take a well-earned break.',
  );
}

/// The last queued task finished.
NotificationCopy allTasksCompletedCopy() {
  return const NotificationCopy(
    title: 'All tasks complete!',
    body: 'Every task banked. Take a well-earned break.',
  );
}

/// A break finished and focus resumes.
NotificationCopy breakCompletedCopy() {
  return const NotificationCopy(
    title: 'Break over',
    body: 'Ready when you are — next focus block.',
  );
}

/// The running timer has one minute left.
NotificationCopy oneMinuteLeftCopy() {
  return const NotificationCopy(
    title: 'One minute left',
    body: 'Wrap up — the bell is close.',
  );
}