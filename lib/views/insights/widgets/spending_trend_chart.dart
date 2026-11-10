import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';

/// One point on the spending trend line.
class SpendingTrendPoint {
  const SpendingTrendPoint({
    required this.axisLabel,
    required this.fullLabel,
    required this.amount,
  });

  /// Short label under the x-axis (e.g. "Mon", "12").
  final String axisLabel;

  /// Label shown in the callout (e.g. "Monday", "Oct 12").
  final String fullLabel;
  final double amount;
}

/// Line chart of spending over time. The latest point is highlighted with a
/// callout showing its amount and the change from the previous point.
/// Tapping another point moves the callout there.
class SpendingTrendChart extends StatefulWidget {
  const SpendingTrendChart({
    super.key,
    required this.points,
    required this.comparisonLabel,
  });

  final List<SpendingTrendPoint> points;

  /// Used in the change line, e.g. "vs previous day".
  final String comparisonLabel;

  @override
  State<SpendingTrendChart> createState() => _SpendingTrendChartState();
}

class _SpendingTrendChartState extends State<SpendingTrendChart> {
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant SpendingTrendChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reset to the latest point when the period/data changes.
    if (oldWidget.points.length != widget.points.length) {
      _selectedIndex = null;
    }
  }

  int get _activeIndex => (_selectedIndex ?? widget.points.length - 1).clamp(
    0,
    widget.points.length - 1,
  );

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    if (points.isEmpty) return const SizedBox.shrink();

    final colorScheme = Theme.of(context).colorScheme;
    final mutedColor = colorScheme.onSurface.withValues(alpha: 0.55);
    final gridColor = colorScheme.onSurface.withValues(alpha: 0.08);

    final maxAmount = points.fold<double>(
      0,
      (max, p) => p.amount > max ? p.amount : max,
    );
    final yInterval = _niceInterval(maxAmount);
    // Extra headroom so the callout never clips at the top.
    final maxY = (maxAmount / yInterval).ceil() * yInterval + yInterval;

    final spots = [
      for (var i = 0; i < points.length; i++)
        FlSpot(i.toDouble(), points[i].amount),
    ];
    final labelStep = (points.length / 6).ceil().clamp(1, points.length);

    final bar = LineChartBarData(
      spots: spots,
      color: AppColors.primary,
      barWidth: 3,
      isCurved: true,
      curveSmoothness: 0.2,
      preventCurveOverShooting: true,
      dotData: FlDotData(
        show: true,
        checkToShowDot: (spot, _) =>
            points.length <= 12 || spot.x.toInt() == _activeIndex,
        getDotPainter: (spot, _, __, ___) {
          final isActive = spot.x.toInt() == _activeIndex;
          return FlDotCirclePainter(
            radius: isActive ? 6 : 4,
            color: AppColors.primary,
            strokeWidth: 2,
            strokeColor: colorScheme.surface,
          );
        },
      ),
      belowBarData: BarAreaData(
        show: true,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.primary.withValues(alpha: 0.25),
            AppColors.primary.withValues(alpha: 0.0),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 220.h,
          child: Padding(
            padding: EdgeInsets.only(right: 16.w, top: 8.h),
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: (points.length - 1).toDouble().clamp(1, double.infinity),
                minY: 0,
                maxY: maxY,
                lineBarsData: [bar],
                showingTooltipIndicators: [
                  ShowingTooltipIndicators([
                    LineBarSpot(bar, 0, spots[_activeIndex]),
                  ]),
                ],
                lineTouchData: LineTouchData(
                  handleBuiltInTouches: false,
                  touchCallback: (event, response) {
                    final spot = response?.lineBarSpots?.firstOrNull;
                    if (spot == null || !event.isInterestedForInteractions) {
                      return;
                    }
                    if (spot.spotIndex != _selectedIndex) {
                      setState(() => _selectedIndex = spot.spotIndex);
                    }
                  },
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => AppColors.primary,
                    tooltipBorderRadius: BorderRadius.circular(12.r),
                    tooltipPadding: EdgeInsets.symmetric(
                      horizontal: 12.w,
                      vertical: 8.h,
                    ),
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipItems: (touchedSpots) => [
                      for (final spot in touchedSpots)
                        _tooltipFor(spot.spotIndex),
                    ],
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: yInterval,
                  getDrawingHorizontalLine: (_) =>
                      FlLine(color: gridColor, strokeWidth: 1),
                ),
                borderData: FlBorderData(
                  show: true,
                  border: Border(
                    left: BorderSide(color: gridColor),
                    bottom: BorderSide(color: gridColor),
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44.w,
                      interval: yInterval,
                      getTitlesWidget: (value, meta) {
                        // Skip the headroom label at the very top.
                        if (value >= maxY) return const SizedBox.shrink();
                        return SideTitleWidget(
                          meta: meta,
                          child: WidgetText(
                            text: _compactPeso(value),
                            fontSize: 10.sp,
                            textColor: mutedColor,
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28.h,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final i = value.toInt();
                        if (value != i.toDouble() ||
                            i < 0 ||
                            i >= points.length) {
                          return const SizedBox.shrink();
                        }
                        final isLast = i == points.length - 1;
                        if (i % labelStep != 0 && !isLast) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          meta: meta,
                          child: WidgetText(
                            text: points[i].axisLabel,
                            fontSize: 10.sp,
                            textColor: mutedColor,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: 8.h),
        Center(
          child: WidgetText(
            text: 'Tap a point to see its details',
            fontSize: 11.sp,
            textColor: mutedColor,
          ),
        ),
      ],
    );
  }

  LineTooltipItem _tooltipFor(int index) {
    final point = widget.points[index];
    final lines = <TextSpan>[
      TextSpan(
        text: '\n${formatPeso(point.amount)}',
        style: TextStyle(
          color: AppColors.white,
          fontSize: 14.sp,
          fontWeight: FontWeight.bold,
        ),
      ),
    ];

    if (index > 0) {
      final diff = point.amount - widget.points[index - 1].amount;
      if (diff != 0) {
        // Up / down triangle
        final arrow = diff > 0 ? '\u25B2' : '\u25BC';
        lines.add(
          TextSpan(
            text:
                '\n$arrow ${formatPeso(diff.abs())} ${widget.comparisonLabel}',
            style: TextStyle(
              color: AppColors.white.withValues(alpha: 0.9),
              fontSize: 10.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
        );
      }
    }

    return LineTooltipItem(
      point.fullLabel,
      TextStyle(color: AppColors.white.withValues(alpha: 0.8), fontSize: 10.sp),
      children: lines,
    );
  }

  /// Rounds the y-axis step to 1/2/5 x 10^n so labels stay readable.
  static double _niceInterval(double max) {
    if (max <= 0) return 100;
    final rough = max / 4;
    var magnitude = 1.0;
    while (magnitude * 10 <= rough) {
      magnitude *= 10;
    }
    for (final step in [1, 2, 5, 10]) {
      if (step * magnitude >= rough) return step * magnitude;
    }
    return 10 * magnitude;
  }

  static const _peso = '\u20B1';

  static String _compactPeso(double value) {
    if (value >= 1000000) return '$_peso${_trim(value / 1000000)}M';
    if (value >= 1000) return '$_peso${_trim(value / 1000)}k';
    return '$_peso${value.toStringAsFixed(0)}';
  }

  static String _trim(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}
