import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/task_models.dart';
import '../models/timer_models.dart';
import '../services/local_storage_service.dart';

/// Owns the local, persisted application preferences.
///
/// Keeps no network or account state: every change stays on-device and is
/// mirrored into the timer and task controllers via the app shell.
class SettingsController extends ChangeNotifier {
  SettingsController({this._storage});

  final LocalStorageService? _storage;
  TimerSettings _settings = const TimerSettings();
  String? _activeSchemeId = 'classic';
  bool _disposed = false;
  bool _onboardingSeen = false;

  TimerSettings get settings => _settings;
  String? get activeSchemeId => _activeSchemeId;

  /// Whether the first-run onboarding guide has already been dismissed.
  bool get onboardingSeen => _onboardingSeen;

  /// Loads persisted settings, if any, then notifies listeners.
  Future<void> hydrate() async {
    final TimerSettings? stored = await _storage?.loadSettings();
    final bool seen = await _storage?.loadOnboardingSeen() ?? false;
    if (_disposed) {
      return;
    }
    if (stored != null) {
      _settings = stored;
      _activeSchemeId = _matchingSchemeId(stored);
    }
    _onboardingSeen = seen;
    notifyListeners();
  }

  /// Atomically replaces the whole settings object (backup import): updates
  /// in-memory state, persists it, and notifies listeners.
  Future<void> replaceSettings(TimerSettings next) async {
    _settings = next;
    _activeSchemeId = _matchingSchemeId(next);
    unawaited(_storage?.saveSettings(next));
    notifyListeners();
  }

  /// Records that the first-run guide has been shown or skipped.
  Future<void> setOnboardingSeen(bool value) async {
    _onboardingSeen = value;
    unawaited(_storage?.saveOnboardingSeen(value));
    notifyListeners();
  }

  /// Applies a built-in [TimerScheme], preserving all other preferences.
  void applyScheme(TimerScheme scheme) {
    _settings = _settings.copyWith(
      pomodoroMinutes: scheme.pomodoroMinutes,
      shortBreakMinutes: scheme.shortBreakMinutes,
      longBreakMinutes: scheme.longBreakMinutes,
      longBreakDelay: scheme.longBreakDelay,
    );
    _activeSchemeId = scheme.id;
    _persist();
    notifyListeners();
  }

  /// Updates individual durations, clamping each to a safe range.
  ///
  /// Any manual change detaches the settings from the active scheme.
  void updateDurations({
    int? pomodoroMinutes,
    int? shortBreakMinutes,
    int? longBreakMinutes,
    int? longBreakDelay,
    int? dailyGoal,
  }) {
    _settings = _settings.copyWith(
      pomodoroMinutes: pomodoroMinutes?.clamp(1, 180).toInt(),
      shortBreakMinutes: shortBreakMinutes?.clamp(1, 60).toInt(),
      longBreakMinutes: longBreakMinutes?.clamp(1, 120).toInt(),
      longBreakDelay: longBreakDelay?.clamp(1, 12).toInt(),
      dailyGoal: dailyGoal?.clamp(1, 40).toInt(),
    );
    _activeSchemeId = null;
    _persist();
    notifyListeners();
  }

  /// Replaces the whole settings object wholesale.
  void updateSettings(TimerSettings next) {
    _settings = next;
    _persist();
    notifyListeners();
  }

  void updateThemePreference(ThemePreference preference) {
    _settings = _settings.copyWith(themePreference: preference);
    _persist();
    notifyListeners();
  }

  void updateMiniModeAlwaysOnTop(bool value) {
    _settings = _settings.copyWith(miniModeAlwaysOnTop: value);
    _persist();
    notifyListeners();
  }

  void updateCloseBehavior(CloseBehavior value) {
    _settings = _settings.copyWith(closeBehavior: value);
    _persist();
    notifyListeners();
  }

  void updateDayStartHour(int hour) {
    _settings = _settings.copyWith(dayStartHour: hour.clamp(0, 23));
    _persist();
    notifyListeners();
  }

  /// Toggles the looping brown-noise ambience played during focus sessions.
  Future<void> setPlayAmbientNoise(bool value) async {
    _settings = _settings.copyWith(playAmbientNoise: value);
    _persist();
    notifyListeners();
  }

  /// Sets the ambient noise volume, clamped to the `0.0 .. 1.0` range.
  Future<void> setAmbientVolume(double value) async {
    _settings = _settings.copyWith(
      ambientVolume: value.clamp(0.0, 1.0).toDouble(),
    );
    _persist();
    notifyListeners();
  }

  /// Adds a custom focus category. Returns `false` when [name] is blank or
  /// duplicates an existing category name (case-insensitively).
  bool addCategory({required String name, required int colorValue}) {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      return false;
    }
    final bool duplicate = _settings.categories.any(
      (FocusCategory category) =>
          category.name.toLowerCase() == trimmed.toLowerCase(),
    );
    if (duplicate) {
      return false;
    }
    _settings = _settings.copyWith(
      categories: <FocusCategory>[
        ..._settings.categories,
        FocusCategory(
          id: _uniqueCategoryId(trimmed),
          name: trimmed,
          colorValue: colorValue,
        ),
      ],
    );
    _persist();
    notifyListeners();
    return true;
  }

  /// Removes the category with [id]. Returns `false` when it does not exist
  /// or when it is the last remaining category.
  bool deleteCategory(String id) {
    if (_settings.categories.length <= 1) {
      return false;
    }
    final List<FocusCategory> next = _settings.categories
        .where((FocusCategory category) => category.id != id)
        .toList();
    if (next.length == _settings.categories.length) {
      return false;
    }
    _settings = _settings.copyWith(categories: next);
    _persist();
    notifyListeners();
    return true;
  }

  /// Builds a slug id from [name], suffixing `-2`, `-3`, ... until unique.
  String _uniqueCategoryId(String name) {
    String slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (slug.isEmpty) {
      slug = 'category';
    }
    final Set<String> existing = _settings.categories
        .map((FocusCategory category) => category.id)
        .toSet();
    String candidate = slug;
    int suffix = 2;
    while (existing.contains(candidate)) {
      candidate = '$slug-$suffix';
      suffix += 1;
    }
    return candidate;
  }

  /// Restores the factory defaults and re-selects the classic scheme.
  void resetToDefaults() {
    _settings = const TimerSettings();
    _activeSchemeId = 'classic';
    _persist();
    notifyListeners();
  }

  void _persist() {
    unawaited(_storage?.saveSettings(_settings));
  }

  String? _matchingSchemeId(TimerSettings settings) {
    for (final TimerScheme scheme in TimerScheme.presets) {
      if (scheme.pomodoroMinutes == settings.pomodoroMinutes &&
          scheme.shortBreakMinutes == settings.shortBreakMinutes &&
          scheme.longBreakMinutes == settings.longBreakMinutes &&
          scheme.longBreakDelay == settings.longBreakDelay) {
        return scheme.id;
      }
    }
    return null;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
