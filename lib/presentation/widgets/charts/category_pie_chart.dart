import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';

class CategoryPieChart extends StatelessWidget {
  final Map<String, double> categoryTotals;
  final double totalAmount;

  const CategoryPieChart({
    super.key,
    required this.categoryTotals,
    required this.totalAmount,
  });

  @override
  Widget build(BuildContext context) {
    if (categoryTotals.isEmpty) {
      return const Center(child: Text('No expense data available'));
    }

    // Size the ring from the space available so it never spills out of
    // its card on narrow phones.
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.maxWidth.clamp(0.0, maxDiameter);
        final outer = side / 2;
        final hole = outer * 0.42;
        // Full width keeps the card stretched; the ring stays centred.
        return SizedBox(
          width: constraints.maxWidth,
          height: side,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: hole,
              sections: _buildSections(outer - hole),
              pieTouchData: PieTouchData(
                touchCallback: (FlTouchEvent event, pieTouchResponse) {},
              ),
            ),
          ),
        );
      },
    );
  }

  static const maxDiameter = 260.0;

  /// Slices smaller than this are too thin for a readable label; the
  /// legend still lists them.
  static const minLabelledPercent = 5.0;

  List<PieChartSectionData> _buildSections(double radius) {
    final List<PieChartSectionData> sections = [];

    categoryTotals.forEach((category, amount) {
      final percentage = (amount / totalAmount) * 100;
      final color = AppConstants.categoryColors[category] ?? Colors.grey;

      sections.add(
        PieChartSectionData(
          color: color,
          value: amount,
          title: percentage >= minLabelledPercent
              ? '${percentage.toStringAsFixed(1)}%'
              : '',
          radius: radius,
          titleStyle: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: AppTheme.onColor(color),
          ),
        ),
      );
    });

    return sections;
  }
}
