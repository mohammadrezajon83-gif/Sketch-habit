import 'package:flutter/material.dart';

import '../../../core/strings/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';

class BarItem {
  const BarItem({
    required this.label,
    required this.value,
    required this.valueText,
  });

  /// Short text under the bar, for example "Dec".
  final String label;
  final double value;

  /// Text above the bar, for example "12".
  final String valueText;
}

/// A simple bar chart drawn with plain widgets. Every bar is announced
/// by screen readers as "label: value".
class BarChartCard extends StatelessWidget {
  const BarChartCard({
    super.key,
    required this.title,
    required this.items,
    this.subtitle,
    this.labelEvery = 1,
  });

  final String title;
  final String? subtitle;
  final List<BarItem> items;

  /// Show the label under every n-th bar only (keeps crowded charts clean).
  final int labelEvery;

  static const double _maxBarHeight = 110;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    double maxValue = 0;
    for (final BarItem item in items) {
      if (item.value > maxValue) maxValue = item.value;
    }
    if (maxValue <= 0) maxValue = 1;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: textTheme.titleMedium),
          if (subtitle != null)
            Text(
              subtitle!,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: AppSpacing.m),
          SizedBox(
            height: _maxBarHeight + 44,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (int i = 0; i < items.length; i++)
                  Expanded(
                    child: _Bar(
                      item: items[i],
                      maxValue: maxValue,
                      showLabel: i % (labelEvery < 1 ? 1 : labelEvery) == 0,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.item,
    required this.maxValue,
    required this.showLabel,
  });

  final BarItem item;
  final double maxValue;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextStyle small = TextStyle(
      fontSize: 10,
      color: scheme.onSurfaceVariant,
    );
    final double height = item.value > 0
        ? (item.value / maxValue) * BarChartCard._maxBarHeight
        : 2;

    return Semantics(
      label: AppStrings.barLabel(item.label, item.valueText),
      excludeSemantics: true,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(item.value > 0 ? item.valueText : '', style: small, maxLines: 1),
          const SizedBox(height: 2),
          Container(
            height: height < 2 ? 2 : height,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: item.value > 0
                  ? scheme.primary
                  : scheme.onSurface.withAlpha(25),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            showLabel ? item.label : '',
            style: small,
            maxLines: 1,
            overflow: TextOverflow.visible,
            softWrap: false,
          ),
        ],
      ),
    );
  }
}

class CategoryItem {
  const CategoryItem({required this.label, required this.count});

  final String label;
  final int count;
}

/// Horizontal bars: one row per category.
class CategoryBarsCard extends StatelessWidget {
  const CategoryBarsCard({
    super.key,
    required this.title,
    required this.items,
  });

  final String title;
  final List<CategoryItem> items;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    int maxCount = 0;
    for (final CategoryItem item in items) {
      if (item.count > maxCount) maxCount = item.count;
    }
    if (maxCount <= 0) maxCount = 1;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s),
          for (final CategoryItem item in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Semantics(
                label: AppStrings.barLabel(item.label, '${item.count}'),
                excludeSemantics: true,
                child: Row(
                  children: [
                    SizedBox(
                      width: 112,
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall,
                      ),
                    ),
                    Expanded(
                      child: Stack(
                        children: [
                          Container(
                            height: 14,
                            decoration: BoxDecoration(
                              color: scheme.onSurface.withAlpha(18),
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                          FractionallySizedBox(
                            widthFactor: item.count / maxCount,
                            child: Container(
                              height: 14,
                              decoration: BoxDecoration(
                                color: scheme.primary,
                                borderRadius: BorderRadius.circular(7),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 36,
                      child: Text(
                        '${item.count}',
                        textAlign: TextAlign.right,
                        style: textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
