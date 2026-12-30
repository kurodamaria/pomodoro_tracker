import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/stats_models.dart';
import '../models/task_models.dart';
import '../models/timer_models.dart';
import '../state/stats_controller.dart';
import '../theme/app_theme.dart';

/// The selectable reporting window for the stats screen.
enum StatsRange {
  today(1, 'Today'),
  week(7, '7 Days'),
  month(30, '30 Days');

  const StatsRange(this.days, this.label);

  final int days;
  final String label;
}

/// Local focus statistics: KPIs, a 7-day chart, and session history.
class StatsScreen extends StatefulWidget {
  const StatsScreen({
    super.key,
    required this.statsController,
    required this.dailyGoal,
    required this.categories,
  });

  final StatsController statsController;
  final int dailyGoal;

  /// Configured focus categories used to label session records.
  final List<FocusCategory> categories;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  StatsRange _range = StatsRange.week;

  Future<void> _exportCsv() async {
    await Clipboard.setData(
      ClipboardData(text: widget.statsController.toCsv()),
    );
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied sessions to clipboard')),
    );
  }

  /// Opens the Session Note dialog for [record] and persists the result.
  ///
  /// Cancel pops nothing and keeps the note as-is; Clear pops an empty
  /// string, which the controller normalizes back to null.
  Future<void> _openNoteDialog(PomodoroSessionRecord record) async {
    final String? result = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) =>
          _SessionNoteDialog(initialNote: record.note),
    );
    if (result == null) {
      return;
    }
    await widget.statsController.updateSessionNote(record.id, result);
  }

  String _formatDateTime(BuildContext context, DateTime dateTime) {
    final MaterialLocalizations localizations = MaterialLocalizations.of(
      context,
    );
    final String date = localizations.formatShortDate(dateTime);
    final String time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(dateTime),
      alwaysUse24HourFormat: MediaQuery.of(context).alwaysUse24HourFormat,
    );
    return '$date $time';
  }

  String _phaseLabel(TimerPhase phase) {
    switch (phase) {
      case TimerPhase.pomodoro:
        return 'Pomodoro';
      case TimerPhase.shortBreak:
        return 'Short Break';
      case TimerPhase.longBreak:
        return 'Long Break';
    }
  }

  /// Resolves a record's category id to its configured name, falling back
  /// to the raw id (or an em dash when the record carries no category).
  String _categoryLabel(String? categoryId) {
    if (categoryId == null) {
      return '—';
    }
    for (final FocusCategory category in widget.categories) {
      if (category.id == categoryId) {
        return category.name;
      }
    }
    return categoryId;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.statsController,
      builder: (BuildContext context, Widget? _) {
        final DateTime now = DateTime.now();
        final int todayCount = widget.statsController.pomodorosOnDate(now);
        final int focusMinutes = widget.statsController.focusMinutesInLastDays(
          _range.days,
        );
        final int pomodoros = widget.statsController.pomodorosInLastDays(
          _range.days,
        );
        final int streak = widget.statsController.currentStreak(now: now);
        final int dailyAvgMinutes = widget.statsController
            .dailyAverageMinutesInLastDays(_range.days, now: now);
        final List<MapEntry<DateTime, int>> series = widget.statsController
            .dailyFocusMinutesSeries(7, now: now);
        final List<PomodoroSessionRecord> records =
            widget.statsController.recentRecords;
        final List<CategoryFocusSummary> breakdown = widget.statsController
            .categoryBreakdownInLastDays(_range.days, now: now);
        final List<DailyFocusCell> heatmap = widget.statsController
            .focusHeatmapCells(now: now);

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Daily cards are always for the current logical day and the
                  // ongoing streak, so they sit outside the selectable range.
                  // Stacks below ~420px so narrow cards never wrap-overflow.
                  LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                          final Widget goalCard = _KpiCard(
                            title: "Today's Goal",
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                _kpiValue('$todayCount / ${widget.dailyGoal}'),
                                const SizedBox(height: 8),
                                LinearProgressIndicator(
                                  value: widget.dailyGoal == 0
                                      ? 0
                                      : (todayCount / widget.dailyGoal)
                                            .clamp(0.0, 1.0)
                                            .toDouble(),
                                ),
                              ],
                            ),
                          );
                          final Widget streakCard = _KpiCard(
                            title: 'Current Streak',
                            child: _kpiValue(
                              '$streak ${streak == 1 ? 'day' : 'days'}',
                            ),
                          );
                          if (constraints.maxWidth < 420) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                goalCard,
                                const SizedBox(height: 12),
                                streakCard,
                              ],
                            );
                          }
                          return IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Expanded(child: goalCard),
                                const SizedBox(width: 12),
                                Expanded(child: streakCard),
                              ],
                            ),
                          );
                        },
                  ),
                  const SizedBox(height: 16),
                  // The range selector is scoped to the KPI row it controls;
                  // Wrap keeps the header intact at narrow widths.
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: <Widget>[
                      const Text(
                        'Summary',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SegmentedButton<StatsRange>(
                        segments: const <ButtonSegment<StatsRange>>[
                          ButtonSegment<StatsRange>(
                            value: StatsRange.today,
                            label: Text('Today'),
                          ),
                          ButtonSegment<StatsRange>(
                            value: StatsRange.week,
                            label: Text('7 Days'),
                          ),
                          ButtonSegment<StatsRange>(
                            value: StatsRange.month,
                            label: Text('30 Days'),
                          ),
                        ],
                        selected: <StatsRange>{_range},
                        showSelectedIcon: false,
                        onSelectionChanged: (Set<StatsRange> selection) =>
                            setState(() => _range = selection.first),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Same narrow-stack rule as the daily cards above.
                  LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                          final Widget focusCard = _KpiCard(
                            title: 'Focus Time',
                            child: _kpiValue(formatFocusMinutes(focusMinutes)),
                          );
                          final Widget pomodorosCard = _KpiCard(
                            title: 'Pomodoros',
                            child: _kpiValue('$pomodoros'),
                          );
                          final Widget avgCard = _KpiCard(
                            title: 'Daily Avg',
                            child: _kpiValue(
                              formatFocusMinutes(dailyAvgMinutes),
                            ),
                          );
                          if (constraints.maxWidth < 420) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                focusCard,
                                const SizedBox(height: 12),
                                pomodorosCard,
                                const SizedBox(height: 12),
                                avgCard,
                              ],
                            );
                          }
                          return IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Expanded(child: focusCard),
                                const SizedBox(width: 12),
                                Expanded(child: pomodorosCard),
                                const SizedBox(width: 12),
                                Expanded(child: avgCard),
                              ],
                            ),
                          );
                        },
                  ),
                  const SizedBox(height: 16),
                  _CategoryBreakdownCard(
                    key: const ValueKey('stats_category_breakdown_card'),
                    summaries: breakdown,
                    categories: widget.categories,
                  ),
                  const SizedBox(height: 16),
                  _ChartCard(series: series),
                  const SizedBox(height: 16),
                  _HeatmapCard(
                    key: const ValueKey('stats_heatmap_card'),
                    cells: heatmap,
                  ),
                  const SizedBox(height: 16),
                  // The header stacks below ~420px so the export/clear actions
                  // can never push the title out of a narrow window.
                  LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                          const Widget title = Text(
                            'Recent Sessions',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          );
                          final Widget actions = Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: <Widget>[
                              OutlinedButton(
                                onPressed: _exportCsv,
                                child: const Text('Export CSV'),
                              ),
                              TextButton(
                                onPressed: widget.statsController.clearHistory,
                                child: const Text('Clear'),
                              ),
                            ],
                          );
                          if (constraints.maxWidth < 420) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                title,
                                const SizedBox(height: 8),
                                actions,
                              ],
                            );
                          }
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: <Widget>[title, const Spacer(), actions],
                          );
                        },
                  ),
                  const SizedBox(height: 8),
                  if (records.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'No completed sessions yet. Finish a Pomodoro to see '
                        'your stats here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface
                              .withValues(alpha: 0.6),
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    )
                  else
                    for (final PomodoroSessionRecord record in records)
                      _SessionTile(
                        record: record,
                        phaseLabel: _phaseLabel(record.phase),
                        category: _categoryLabel(record.categoryId),
                        timestamp: _formatDateTime(context, record.completedAt),
                        onEditNote: _openNoteDialog,
                      ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _kpiValue(String value) {
    return Text(
      value,
      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
    );
  }
}

/// Dialog for adding or editing the reflection note of one session.
///
/// The [TextEditingController] is owned by this state and disposed in
/// [State.dispose], so the dialog's exit animation can never touch a
/// controller that is already gone.
class _SessionNoteDialog extends StatefulWidget {
  const _SessionNoteDialog({required this.initialNote});

  /// The session's existing note, or null when it has none yet.
  final String? initialNote;

  @override
  State<_SessionNoteDialog> createState() => _SessionNoteDialogState();
}

class _SessionNoteDialogState extends State<_SessionNoteDialog> {
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(text: widget.initialNote ?? '');
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Session Note'),
      content: TextField(
        key: const Key('session_note_field'),
        controller: _noteController,
        autofocus: true,
        maxLines: 3,
        maxLength: 280,
        decoration: const InputDecoration(
          hintText: 'What went well? Any blockers?',
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        if (widget.initialNote != null)
          TextButton(
            onPressed: () => Navigator.of(context).pop(''),
            child: const Text('Clear'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_noteController.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface
                    .withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.series});

  final List<MapEntry<DateTime, int>> series;

  static const List<String> _weekdayLabels = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  @override
  Widget build(BuildContext context) {
    final int maxMinutes = series.fold<int>(
      0,
      (int max, MapEntry<DateTime, int> entry) =>
          entry.value > max ? entry.value : max,
    );

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Last 7 Days (Minutes)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            // Narrow windows get horizontally scrollable fixed-width
            // columns so the value/weekday labels can never wrap-overflow;
            // wide windows keep the stretched Expanded layout.
            LayoutBuilder(
              builder:
                  (
                    BuildContext context,
                    BoxConstraints constraints,
                  ) {
                    final bool narrow = constraints.maxWidth < 420;
                    final List<Widget> columns = <Widget>[
                      for (final MapEntry<DateTime, int> entry in series)
                        narrow
                            ? SizedBox(
                                width: 48,
                                child: _chartColumn(entry, maxMinutes),
                              )
                            : Expanded(child: _chartColumn(entry, maxMinutes)),
                    ];
                    return SizedBox(
                      height: 130,
                      child: narrow
                          ? SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: columns,
                              ),
                            )
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: columns,
                            ),
                    );
                  },
            ),
          ],
        ),
      ),
    );
  }

  Widget _chartColumn(MapEntry<DateTime, int> entry, int maxMinutes) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: <Widget>[
        Text(
          '${entry.value}m',
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          height: entry.value == 0 || maxMinutes == 0
              ? 0
              : ((entry.value / maxMinutes) * 72).clamp(4.0, 72.0).toDouble(),
          margin: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: AppTheme.brandCrimson,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _weekdayLabels[entry.key.weekday - 1],
          style: const TextStyle(fontSize: 11),
        ),
      ],
    );
  }
}

/// Human-readable focus duration: `45m` or `2h 5m`.
String formatFocusMinutes(int minutes) {
  if (minutes >= 60) {
    return '${minutes ~/ 60}h ${minutes % 60}m';
  }
  return '${minutes}m';
}

/// Step 12: per-category focus breakdown for the active reporting window.
class _CategoryBreakdownCard extends StatelessWidget {
  const _CategoryBreakdownCard({
    super.key,
    required this.summaries,
    required this.categories,
  });

  final List<CategoryFocusSummary> summaries;
  final List<FocusCategory> categories;

  /// Neutral gray for orphaned ids and the synthetic uncategorized bucket.
  static const Color _neutral = Color(0xFF9E9E9E);

  (String, Color) _resolve(String categoryId) {
    if (categoryId == 'uncategorized') {
      return ('Uncategorized', _neutral);
    }
    for (final FocusCategory category in categories) {
      if (category.id == categoryId) {
        return (category.name, Color(category.colorValue));
      }
    }
    return (categoryId, _neutral);
  }

  Widget _row(
    BuildContext context,
    CategoryFocusSummary summary, {
    required bool first,
  }) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final (String name, Color color) = _resolve(summary.categoryId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (!first) const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              '${formatFocusMinutes(summary.minutes)} · '
              '${(summary.share * 100).round()}%',
              style: TextStyle(
                fontSize: 12,
                color: colors.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: summary.share.clamp(0.0, 1.0).toDouble(),
            minHeight: 4,
            backgroundColor: colors.onSurface.withValues(alpha: 0.08),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'By Category',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            if (summaries.isEmpty)
              Text(
                'No focus sessions in this range yet.',
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: colors.onSurface.withValues(alpha: 0.6),
                ),
              )
            else
              for (int i = 0; i < summaries.length; i++)
                _row(context, summaries[i], first: i == 0),
          ],
        ),
      ),
    );
  }
}

/// Step 12: GitHub-style 12-week focus activity heatmap.
class _HeatmapCard extends StatelessWidget {
  const _HeatmapCard({super.key, required this.cells});

  final List<DailyFocusCell> cells;

  static const double _cellSize = 12;
  static const double _gap = 3;

  /// Five-level intensity: 0 is a theme-aware surface tint, 1..25 -> 0.25,
  /// 26..50 -> 0.50, 51..100 -> 0.75, >100 -> 1.0 brand crimson alpha.
  Color _intensity(BuildContext context, int minutes) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    if (minutes == 0) {
      return colors.onSurface.withValues(alpha: 0.08);
    }
    final double alpha;
    if (minutes <= 25) {
      alpha = 0.25;
    } else if (minutes <= 50) {
      alpha = 0.5;
    } else if (minutes <= 100) {
      alpha = 0.75;
    } else {
      alpha = 1.0;
    }
    return AppTheme.brandCrimson.withValues(alpha: alpha);
  }

  Widget _heatmapCell(BuildContext context, DailyFocusCell cell) {
    final DateTime date = cell.logicalDate;
    final String label =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    return Tooltip(
      message:
          '$label · ${cell.minutes}m · ${cell.pomodoros} '
          '${cell.pomodoros == 1 ? 'pomodoro' : 'pomodoros'}',
      child: Container(
        key: Key('heatmap_cell_${cell.dayKey}'),
        width: _cellSize,
        height: _cellSize,
        decoration: BoxDecoration(
          color: _intensity(context, cell.minutes),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    const List<int> legendMinutes = <int>[0, 10, 35, 75, 150];
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Wrap keeps the header intact at narrow widths.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: <Widget>[
                const Text(
                  'Focus Activity (12 Weeks)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'Less',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(width: 4),
                    for (final int minutes in legendMinutes) ...<Widget>[
                      Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        decoration: BoxDecoration(
                          color: _intensity(context, minutes),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                    const SizedBox(width: 4),
                    Text(
                      'More',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Horizontal scroll so the grid never overflows at 260px/360px.
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (int week = 0; week < 12; week++) ...<Widget>[
                    if (week > 0) const SizedBox(width: _gap),
                    Column(
                      children: <Widget>[
                        for (int row = 0; row < 7; row++) ...<Widget>[
                          if (row > 0) const SizedBox(height: _gap),
                          _heatmapCell(context, cells[week * 7 + row]),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({
    required this.record,
    required this.phaseLabel,
    required this.category,
    required this.timestamp,
    required this.onEditNote,
  });

  final PomodoroSessionRecord record;
  final String phaseLabel;
  final String category;
  final String timestamp;
  final ValueChanged<PomodoroSessionRecord> onEditNote;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String? note = record.note;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Expanded keeps the text column from ever pushing the note
            // action out of narrow layouts (260px / 360px).
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    record.taskTitle ?? 'Untitled session',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '$phaseLabel · $category · ${record.durationMinutes} '
                    'min · $timestamp',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  if (note != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        note,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.onSurface.withValues(alpha: 0.75),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              key: Key('edit_note_${record.id}'),
              visualDensity: VisualDensity.compact,
              icon: Icon(
                note == null ? Icons.note_add_outlined : Icons.edit_note,
              ),
              tooltip: note == null ? 'Add note' : 'Edit note',
              onPressed: () => onEditNote(record),
            ),
          ],
        ),
      ),
    );
  }
}
