import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class BarChartItem {
  const BarChartItem({
    required this.label,
    required this.value,
    required this.description,
  });

  /// Короткая подпись под столбиком.
  final String label;
  final double value;

  /// Полное значение словами: для подписи выбранного и для чтения вслух.
  final String description;
}

/// Столбики одного ряда. Нажатие выбирает столбик, повторное — снимает выбор;
/// значение выбранного показывает экран, на котором стоит график.
class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
  });

  static const _height = 132.0;

  final List<BarChartItem> items;
  final int? selected;
  final ValueChanged<int?> onSelect;

  @override
  Widget build(BuildContext context) {
    final max = items.fold(0.0, (max, i) => i.value > max ? i.value : max);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (index, item) in items.indexed)
          Expanded(
            child: Semantics(
              button: true,
              selected: index == selected,
              label: item.description,
              excludeSemantics: true,
              onTap: () => onSelect(index == selected ? null : index),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(index == selected ? null : index),
                child: _bar(context, index, item, max),
              ),
            ),
          ),
      ],
    );
  }

  Widget _bar(BuildContext context, int index, BarChartItem item, double max) {
    final colors = context.colors;
    final isSelected = index == selected;
    // Ненулевое значение видно всегда, каким бы маленьким оно ни было.
    final height = item.value <= 0
        ? 0.0
        : (item.value / max * _height).clamp(3.0, _height);
    return Column(
      children: [
        Container(
          height: _height,
          alignment: Alignment.bottomCenter,
          padding: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.border)),
          ),
          child: Container(
            height: height,
            constraints: const BoxConstraints(maxWidth: 24),
            decoration: BoxDecoration(
              color: selected == null || isSelected
                  ? colors.primary
                  : colors.primary.withValues(alpha: 0.35),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(4)),
            ),
          ),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            item.label,
            maxLines: 1,
            // Двенадцать подписей помещаются в ряд только в своём размере; то
            // же самое крупным шрифтом написано вне графика.
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: isSelected ? colors.textPrimary : colors.textSecondary,
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w700 : null,
            ),
          ),
        ),
      ],
    );
  }
}
