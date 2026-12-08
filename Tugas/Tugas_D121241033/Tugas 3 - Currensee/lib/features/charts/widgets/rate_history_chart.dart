import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/number_formatter.dart';
import '../../../data/models/historical_rate_point.dart';

/// Interactive historical exchange rate line chart built with `fl_chart`.
class RateHistoryChart extends StatelessWidget {
  const RateHistoryChart({
    super.key,
    required this.points,
    required this.baseCode,
    required this.targetCode,
    required this.range,
    required this.numberFormat,
  });

  final List<HistoricalRatePoint> points;
  final String baseCode;
  final String targetCode;
  final ChartRange range;
  final NumberFormatPreference numberFormat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final rates = points.map((p) => p.rate).toList();
    final minVal = rates.reduce(math.min);
    final maxVal = rates.reduce(math.max);
    final rawSpan = maxVal - minVal;
    final padding = rawSpan == 0
        ? (minVal == 0 ? 1.0 : minVal * 0.02)
        : rawSpan * 0.14;
    final minY = minVal - padding;
    final maxY = maxVal + padding;
    final yInterval = (maxY - minY) / 4;

    final spots = List<FlSpot>.generate(
      points.length,
      (i) => FlSpot(i.toDouble(), points[i].rate),
    );

    final isPositive =
        points.length >= 2 ? points.last.rate >= points.first.rate : true;
    final lineColor = isPositive ? AppColors.secondary : AppColors.negative;

    final xInterval = points.length <= 4
        ? 1.0
        : ((points.length - 1) / 3).ceilToDouble();

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 20, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$baseCode / $targetCode Trend (${range.fullLabel})',
                    style: theme.textTheme.titleMedium,
                  ),
                  Text(
                    '${points.length} pts',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 240,
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: (points.length - 1).toDouble().clamp(1, double.infinity),
                  minY: minY,
                  maxY: maxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: yInterval > 0 ? yInterval : 1,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color: theme.colorScheme.outlineVariant.withValues(
                        alpha: 0.7,
                      ),
                      strokeWidth: 1,
                      dashArray: [4, 4],
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 58,
                        interval: yInterval > 0 ? yInterval : 1,
                        getTitlesWidget: (value, meta) {
                          if (value == minY || value == maxY) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Text(
                              _compactAxisValue(value),
                              textAlign: TextAlign.right,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 10,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        interval: xInterval,
                        getTitlesWidget: (value, meta) {
                          final idx = value.round();
                          if (idx < 0 || idx >= points.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              DateFormatter.formatShortDate(
                                points[idx].date,
                                includeYear: range == ChartRange.oneYear,
                              ),
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 10,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineTouchData: LineTouchData(
                    handleBuiltInTouches: true,
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) =>
                          isDark ? AppColors.darkSurfaceMuted : AppColors.primary,
                      tooltipBorderRadius: BorderRadius.circular(10),
                      getTooltipItems: (touchedSpots) {
                        return touchedSpots.map((spot) {
                          final idx = spot.x.round().clamp(0, points.length - 1);
                          final point = points[idx];
                          return LineTooltipItem(
                            '${DateFormatter.formatApiDate(point.date)}\n'
                            '${NumberFormatter.formatRate(point.rate, preference: numberFormat)} $targetCode',
                            const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          );
                        }).toList();
                      },
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      preventCurveOverShooting: true,
                      color: lineColor,
                      barWidth: 2.8,
                      isStrokeCapRound: true,
                      dotData: FlDotData(show: points.length <= 12),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            lineColor.withValues(alpha: 0.24),
                            lineColor.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _compactAxisValue(double value) {
    final abs = value.abs();
    if (abs >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
    if (abs >= 10000) return '${(value / 1000).toStringAsFixed(1)}k';
    if (abs >= 100) return value.toStringAsFixed(0);
    if (abs >= 1) return value.toStringAsFixed(2);
    return value.toStringAsFixed(4);
  }
}
