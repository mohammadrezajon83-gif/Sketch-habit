import 'package:flutter/material.dart';

import '../../../core/strings/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../data/repositories/streak_repository.dart';
import '../../../domain/streak/day_status.dart';

const Color _freezeColor = Color(0xFF4FA3D1);

/// Short spoken description of a day status (for screen readers and chips).
String statusDescription(DayStatus status) {
  switch (status) {
    case DayStatus.active:
      return AppStrings.statusDrawn;
    case DayStatus.frozen:
      return AppStrings.statusFrozen;
    case DayStatus.rest:
      return AppStrings.statusRest;
    case DayStatus.missed:
      return AppStrings.statusMissed;
    case DayStatus.pending:
      return AppStrings.statusToday;
    case DayStatus.none:
      return '';
  }
}

DayStatus statusOfDay(StreakSummary summary, String day) {
  return dayStatusFor(
    day: day,
    today: summary.today,
    activeDates: summary.activeDates,
    frozenDates: summary.frozenDates,
    restWeekdays: summary.restWeekdays,
    policy: summary.policy,
    firstActiveDate: summary.firstActiveDate,
  );
}

/// Month view. Drawn days are filled, freeze days have a snowflake,
/// rest days a moon, missed days a small cross, and today has a ring.
/// Shapes differ, so the meaning never depends on colour alone.
class ActivityCalendar extends StatefulWidget {
  const ActivityCalendar({
    super.key,
    required this.summary,
    required this.onDayTap,
  });

  final StreakSummary summary;
  final ValueChanged<String> onDayTap;

  @override
  State<ActivityCalendar> createState() => _ActivityCalendarState();
}

class _ActivityCalendarState extends State<ActivityCalendar> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final DateTime t = dateFromKey(widget.summary.today);
    _month = DateTime(t.year, t.month);
  }

  bool get _canGoNext {
    final DateTime t = dateFromKey(widget.summary.today);
    return _month.year < t.year ||
        (_month.year == t.year && _month.month < t.month);
  }

  void _shift(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    final int daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final int leading = DateTime(_month.year, _month.month, 1).weekday - 1;
    final int rowCount = ((leading + daysInMonth) / 7).ceil();

    final List<Widget> rows = <Widget>[];
    for (int r = 0; r < rowCount; r++) {
      final List<Widget> cells = <Widget>[];
      for (int c = 0; c < 7; c++) {
        final int day = r * 7 + c - leading + 1;
        if (day < 1 || day > daysInMonth) {
          cells.add(const Expanded(child: SizedBox(height: 44)));
          continue;
        }
        final String key = dateKeyFromDate(
          DateTime(_month.year, _month.month, day),
        );
        final DayStatus status = statusOfDay(widget.summary, key);
        final bool isFuture = key.compareTo(widget.summary.today) > 0;
        cells.add(
          Expanded(
            child: _DayCell(
              day: day,
              dateKey: key,
              status: status,
              isToday: key == widget.summary.today,
              onTap: isFuture ? null : () => widget.onDayTap(key),
            ),
          ),
        );
      }
      rows.add(Row(children: cells));
    }

    return Column(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: AppStrings.calendarPrev,
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _shift(-1),
            ),
            Expanded(
              child: Text(
                '${AppStrings.monthsLong[_month.month - 1]} ${_month.year}',
                textAlign: TextAlign.center,
                style: textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: AppStrings.calendarNext,
              icon: const Icon(Icons.chevron_right),
              onPressed: _canGoNext ? () => _shift(1) : null,
            ),
          ],
        ),
        Row(
          children: [
            for (final String name in AppStrings.weekdaysShort)
              Expanded(
                child: Center(
                  child: Text(
                    name.substring(0, 1),
                    style: textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        ...rows,
        const SizedBox(height: AppSpacing.s),
        const _Legend(),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.dateKey,
    required this.status,
    required this.isToday,
    required this.onTap,
  });

  final int day;
  final String dateKey;
  final DayStatus status;
  final bool isToday;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    Color? fill;
    Color textColor = scheme.onSurface;
    IconData? badge;
    Color badgeColor = scheme.onSurfaceVariant;

    switch (status) {
      case DayStatus.active:
        fill = scheme.primary;
        textColor = scheme.onPrimary;
        break;
      case DayStatus.frozen:
        fill = _freezeColor.withAlpha(70);
        badge = Icons.ac_unit;
        badgeColor = _freezeColor;
        break;
      case DayStatus.rest:
        fill = scheme.onSurface.withAlpha(20);
        badge = Icons.bedtime_outlined;
        break;
      case DayStatus.missed:
        textColor = scheme.onSurfaceVariant;
        badge = Icons.close;
        badgeColor = scheme.error;
        break;
      case DayStatus.pending:
        break;
      case DayStatus.none:
        textColor = scheme.onSurfaceVariant;
        break;
    }

    final String description = statusDescription(status);
    final String label = <String>[
      formatDateKey(dateKey),
      if (description.isNotEmpty) description,
      if (isToday && status != DayStatus.pending) 'today',
    ].join(', ');

    return Semantics(
      button: onTap != null,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Center(
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: fill,
                border: isToday
                    ? Border.all(color: scheme.primary, width: 2)
                    : null,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    '$day',
                    style: TextStyle(
                      color: textColor,
                      fontWeight:
                          isToday ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  if (badge != null)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Icon(badge, size: 12, color: badgeColor),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: AppSpacing.m,
      runSpacing: AppSpacing.xs,
      alignment: WrapAlignment.center,
      children: [
        _LegendItem(
          marker: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: scheme.primary,
            ),
          ),
          label: AppStrings.legendDrawn,
        ),
        const _LegendItem(
          marker: Icon(Icons.ac_unit, size: 14, color: _freezeColor),
          label: AppStrings.legendFreeze,
        ),
        _LegendItem(
          marker: Icon(
            Icons.bedtime_outlined,
            size: 14,
            color: scheme.onSurfaceVariant,
          ),
          label: AppStrings.legendRest,
        ),
        _LegendItem(
          marker: Icon(Icons.close, size: 14, color: scheme.error),
          label: AppStrings.legendMissed,
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.marker, required this.label});

  final Widget marker;
  final String label;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        marker,
        const SizedBox(width: 4),
        Text(label, style: textTheme.bodySmall),
      ],
    );
  }
}
