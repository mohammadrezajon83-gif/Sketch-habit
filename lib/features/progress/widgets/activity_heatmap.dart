import 'package:flutter/material.dart';

import '../../../core/strings/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../domain/stats/stats_helpers.dart';

enum _HeatMode { month, year }

/// GitHub-style contribution graph. Each square is one day:
/// none, light (1 drawing), moderate (2-3) or high (4 or more).
class ActivityHeatmap extends StatefulWidget {
  const ActivityHeatmap({
    super.key,
    required this.drawingsPerDay,
    required this.today,
  });

  final Map<String, int> drawingsPerDay;
  final String today;

  @override
  State<ActivityHeatmap> createState() => _ActivityHeatmapState();
}

class _ActivityHeatmapState extends State<ActivityHeatmap> {
  _HeatMode _mode = _HeatMode.month;
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    final DateTime t = dateFromKey(widget.today);
    _year = t.year;
    _month = t.month;
  }

  bool get _atLatest {
    final DateTime t = dateFromKey(widget.today);
    if (_mode == _HeatMode.month) {
      return _year == t.year && _month == t.month;
    }
    return _year == t.year;
  }

  void _shift(int delta) {
    setState(() {
      if (_mode == _HeatMode.month) {
        final DateTime d = DateTime(_year, _month + delta);
        _year = d.year;
        _month = d.month;
      } else {
        _year += delta;
      }
    });
  }

  Color _colorFor(int level, ColorScheme scheme) {
    switch (level) {
      case 0:
        return scheme.onSurface.withAlpha(18);
      case 1:
        return scheme.primary.withAlpha(90);
      case 2:
        return scheme.primary.withAlpha(170);
      default:
        return scheme.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isMonth = _mode == _HeatMode.month;

    // The period to show.
    final DateTime first =
        isMonth ? DateTime(_year, _month, 1) : DateTime(_year, 1, 1);
    final DateTime last =
        isMonth ? DateTime(_year, _month + 1, 0) : DateTime(_year, 12, 31);
    final String firstKey = dateKeyFromDate(first);
    final String lastKey = dateKeyFromDate(last);

    final String period = isMonth
        ? '${AppStrings.monthsLong[_month - 1]} $_year'
        : '$_year';

    // The grid starts on the Monday on or before the first day.
    final DateTime gridStart = DateTime(
      first.year,
      first.month,
      first.day - (first.weekday - 1),
    );
    final int weekCount =
        daysBetweenKeys(dateKeyFromDate(gridStart), lastKey) ~/ 7 + 1;

    final double cell = isMonth ? 30 : 12;
    final double gap = isMonth ? 2 : 1;
    final double extent = cell + gap * 2;

    int drawingDays = 0;
    int drawings = 0;

    final List<Widget> columns = <Widget>[];
    for (int w = 0; w < weekCount; w++) {
      final List<Widget> cells = <Widget>[];
      for (int d = 0; d < 7; d++) {
        final DateTime date = DateTime(
          gridStart.year,
          gridStart.month,
          gridStart.day + w * 7 + d,
        );
        final String key = dateKeyFromDate(date);
        final bool inPeriod =
            key.compareTo(firstKey) >= 0 && key.compareTo(lastKey) <= 0;
        if (!inPeriod) {
          cells.add(SizedBox(width: extent, height: extent));
          continue;
        }
        final bool isFuture = key.compareTo(widget.today) > 0;
        final int count = isFuture ? 0 : (widget.drawingsPerDay[key] ?? 0);
        if (count > 0) {
          drawingDays += 1;
          drawings += count;
        }
        cells.add(
          Padding(
            padding: EdgeInsets.all(gap),
            child: Container(
              width: cell,
              height: cell,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isFuture
                    ? Colors.transparent
                    : _colorFor(heatLevel(count), scheme),
                borderRadius: BorderRadius.circular(isMonth ? 8 : 3),
                border: isFuture
                    ? Border.all(color: scheme.onSurface.withAlpha(25))
                    : null,
              ),
              child: isMonth
                  ? Text(
                      '${date.day}',
                      style: TextStyle(
                        fontSize: 11,
                        color: heatLevel(count) >= 2
                            ? scheme.onPrimary
                            : scheme.onSurfaceVariant,
                      ),
                    )
                  : null,
            ),
          ),
        );
      }
      columns.add(Column(children: cells));
    }

    final Widget weekdayLabels = Column(
      children: [
        for (int i = 0; i < 7; i++)
          SizedBox(
            width: 16,
            height: extent,
            child: Center(
              child: Text(
                i.isEven ? AppStrings.weekdaysShort[i].substring(0, 1) : '',
                style: TextStyle(fontSize: 9, color: scheme.onSurfaceVariant),
              ),
            ),
          ),
      ],
    );

    final Widget grid = isMonth
        ? Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [weekdayLabels, ...columns],
          )
        : SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: Row(children: [weekdayLabels, ...columns]),
          );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppStrings.heatmapTitle, style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<_HeatMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment<_HeatMode>(
                  value: _HeatMode.month,
                  label: Text(AppStrings.heatMonth),
                ),
                ButtonSegment<_HeatMode>(
                  value: _HeatMode.year,
                  label: Text(AppStrings.heatYear),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (Set<_HeatMode> selection) {
                setState(() => _mode = selection.first);
              },
            ),
          ),
          Row(
            children: [
              IconButton(
                tooltip: AppStrings.heatPrev,
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _shift(-1),
              ),
              Expanded(
                child: Text(
                  period,
                  textAlign: TextAlign.center,
                  style: textTheme.titleSmall,
                ),
              ),
              IconButton(
                tooltip: AppStrings.heatNext,
                icon: const Icon(Icons.chevron_right),
                onPressed: _atLatest ? null : () => _shift(1),
              ),
            ],
          ),
          Semantics(
            label: AppStrings.heatmapSummary(period, drawingDays, drawings),
            child: ExcludeSemantics(child: grid),
          ),
          const SizedBox(height: AppSpacing.s),
          Text(
            AppStrings.heatmapSummary(period, drawingDays, drawings),
            style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.s),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(AppStrings.heatLess, style: textTheme.bodySmall),
              const SizedBox(width: 4),
              for (int level = 0; level <= 3; level++)
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  decoration: BoxDecoration(
                    color: _colorFor(level, scheme),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              const SizedBox(width: 4),
              Text(AppStrings.heatMore, style: textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}
