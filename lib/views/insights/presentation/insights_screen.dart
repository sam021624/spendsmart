import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/providers/bill_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/services/ai_service.dart';

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  bool isPieChart = true;

  @override
  Widget build(BuildContext context) {
    final envelopesAsync = ref.watch(envelopesStreamProvider);
    final billsAsync = ref.watch(allBillsStreamProvider);
    final aiTipAsync = ref.watch(aiTipProvider);

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(
          text: "AI Insights",
          fontWeight: FontWeight.bold,
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            aiTipAsync.when(
              data: (tip) => _buildAICoachCard(tip),
              loading: () => _buildAICoachCard("Analyzing your budget..."),
              error: (e, _) => _buildAICoachCard("Stay focused on your goals!"),
            ),

            SizedBox(height: 16.h),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const WidgetText(
                  text: "Spending Breakdown",
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
                TextButton.icon(
                  onPressed: () => setState(() => isPieChart = !isPieChart),
                  icon: Icon(
                    isPieChart ? Ionicons.bar_chart : Ionicons.pie_chart,
                    size: 16.sp,
                  ),
                  label: WidgetText(
                    text: isPieChart ? "Show Bar" : "Show Pie",
                    fontSize: 12.sp,
                    textColor: Colors.blue,
                  ),
                ),
              ],
            ),

            SizedBox(height: 8.h),

            envelopesAsync.when(
              data: (envelopes) {
                if (envelopes.isEmpty) return _buildEmptyState();
                return isPieChart
                    ? _buildSpendingPieChart(envelopes)
                    : _buildSpendingBarChart(envelopes);
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => const SizedBox(),
            ),

            SizedBox(height: 24.h),

            const WidgetText(
              text: "Smart Suggestions",
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
            SizedBox(height: 8.h),

            envelopesAsync.when(
              data: (envelopes) => billsAsync.when(
                data: (bills) {
                  final urgentBills = bills
                      .where(
                        (b) =>
                            !b.isPaid &&
                            b.dueDate.difference(DateTime.now()).inDays <= 3,
                      )
                      .toList();

                  final lowEnvelopes = envelopes
                      .where(
                        (e) =>
                            (e.remainingAmount / e.budgetAmount) < 0.1 &&
                            e.remainingAmount > 0,
                      )
                      .toList();

                  return Column(
                    children: [
                      if (urgentBills.isNotEmpty)
                        _buildSuggestionCard(
                          title: "Pay ${urgentBills.first.name} soon",
                          subtitle:
                              "It's due in ${urgentBills.first.dueDate.difference(DateTime.now()).inDays} days.",
                          icon: Ionicons.alert_circle,
                          color: Colors.redAccent,
                        ),
                      if (lowEnvelopes.isNotEmpty)
                        _buildSuggestionCard(
                          title: "Slow down on ${lowEnvelopes.first.name}",
                          subtitle:
                              "You only have ₱${lowEnvelopes.first.remainingAmount.toInt()} left.",
                          icon: Ionicons.trending_down,
                          color: Colors.orange,
                        ),
                      if (urgentBills.isEmpty && lowEnvelopes.isEmpty)
                        _buildSuggestionCard(
                          title: "Budget is Healthy",
                          subtitle:
                              "You're on track to hit your goals this month!",
                          icon: Ionicons.checkmark_done_circle,
                          color: Colors.green,
                        ),
                    ],
                  );
                },
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => const SizedBox(),
              ),
              loading: () => const SizedBox(),
              error: (e, _) => const SizedBox(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpendingPieChart(List<EnvelopeModel> envelopes) {
    double totalBudget = envelopes.fold(0, (sum, e) => sum + e.budgetAmount);

    double totalRemaining = envelopes.fold(
      0,
      (sum, e) => sum + e.remainingAmount,
    );

    return Column(
      children: [
        SizedBox(
          height: 180.h,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 40.r,
              sections: [
                ...envelopes.map((e) {
                  final spent = e.budgetAmount - e.remainingAmount;
                  if (spent <= 0) return null;

                  return PieChartSectionData(
                    color: _getCategoryColor(e.name),
                    value: spent,
                    title:
                        "${((spent / totalBudget) * 100).toStringAsFixed(0)}%",
                    radius: 50.r,
                    titleStyle: TextStyle(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  );
                }).whereType<PieChartSectionData>(),

                PieChartSectionData(
                  color: Colors.grey.withValues(alpha: 0.2),
                  value: totalRemaining > 0 ? totalRemaining : 0.1,
                  title: totalRemaining > 0
                      ? "${((totalRemaining / totalBudget) * 100).toStringAsFixed(0)}%"
                      : "",
                  radius: 45.r,
                  titleStyle: TextStyle(fontSize: 10.sp, color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
        _buildLegend(envelopes),
      ],
    );
  }

  Widget _buildSpendingBarChart(List<EnvelopeModel> envelopes) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 250.h,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY:
                  envelopes.fold(
                    0.0,
                    (max, e) => e.budgetAmount > max ? e.budgetAmount : max,
                  ) *
                  1.3,
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                show: true,
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 40.h,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index >= 0 && index < envelopes.length) {
                        return Padding(
                          padding: EdgeInsets.only(top: 10.h),
                          child: WidgetText(
                            text: envelopes[index].name,
                            fontSize: 9.sp,
                            textColor: Colors.grey,
                          ),
                        );
                      }
                      return const SizedBox();
                    },
                  ),
                ),
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
              ),
              barGroups: envelopes.asMap().entries.map((entry) {
                final e = entry.value;
                final spent = e.budgetAmount - e.remainingAmount;
                final displaySpent = spent < 0 ? 0.0 : spent;

                return BarChartGroupData(
                  x: entry.key,
                  showingTooltipIndicators: [0],
                  barRods: [
                    BarChartRodData(
                      toY: displaySpent,
                      color: _getCategoryColor(e.name),
                      width: 22.w,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(6.r),
                        topRight: Radius.circular(6.r),
                      ),
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: e.budgetAmount,
                        color: Colors.grey.withValues(alpha: 0.1),
                      ),
                    ),
                  ],
                );
              }).toList(),
              barTouchData: BarTouchData(
                enabled: false,
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => Colors.transparent,
                  tooltipPadding: EdgeInsets.zero,
                  tooltipMargin: 8,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    return BarTooltipItem(
                      "₱${rod.toY.toInt()}",
                      TextStyle(
                        color: _getCategoryColor(envelopes[groupIndex].name),
                        fontWeight: FontWeight.bold,
                        fontSize: 10.sp,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        _buildLegend(envelopes),
      ],
    );
  }

  Widget _buildLegend(List<EnvelopeModel> envelopes) {
    final totalBudget = envelopes.fold(0.0, (sum, e) => sum + e.budgetAmount);
    final totalRemaining = envelopes.fold(
      0.0,
      (sum, e) => sum + e.remainingAmount,
    );
    final totalSpent = totalBudget - totalRemaining;

    return Padding(
      padding: EdgeInsets.only(top: 8.h),
      child: Column(
        children: [
          ...envelopes.map((e) => _buildLegendItem(e, totalBudget)),

          _buildUnusedLegendItem(totalRemaining, totalBudget),

          _buildTotalRow(totalSpent, totalBudget),
        ],
      ),
    );
  }

  Widget _buildLegendItem(EnvelopeModel e, double totalBudget) {
    final spent = e.budgetAmount - e.remainingAmount;
    final percentage = totalBudget > 0
        ? (spent / totalBudget * 100).toInt()
        : 0;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6.h),
      child: Row(
        children: [
          Container(
            width: 10.w,
            height: 10.w,
            decoration: BoxDecoration(
              color: _getCategoryColor(e.name),
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: WidgetText(
              text: e.name,
              fontSize: 13.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
          Row(
            children: [
              WidgetText(
                text: "$percentage% ",
                fontSize: 12.sp,
                textColor: Colors.grey,
              ),
              WidgetText(
                text: "₱${spent.toInt()}",
                fontSize: 13.sp,
                fontWeight: FontWeight.bold,
                textColor: spent >= e.budgetAmount
                    ? Colors.red
                    : Theme.of(context).colorScheme.onSurface,
              ),
              WidgetText(
                text: " / ₱${e.budgetAmount.toInt()}",
                fontSize: 12.sp,
                textColor: Colors.grey,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUnusedLegendItem(double remaining, double totalBudget) {
    final percentage = totalBudget > 0
        ? (remaining / totalBudget * 100).toInt()
        : 0;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6.h),
      child: Row(
        children: [
          Container(
            width: 10.w,
            height: 10.w,
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.4),
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: WidgetText(
              text: "Unused Budget",
              fontSize: 13.sp,
              textColor: Colors.grey,
            ),
          ),
          Row(
            children: [
              WidgetText(
                text: "$percentage% ",
                fontSize: 12.sp,
                textColor: Colors.grey,
              ),
              WidgetText(
                text: "₱${remaining.toInt()}",
                fontSize: 13.sp,
                fontWeight: FontWeight.bold,
                textColor: Colors.grey,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTotalRow(double spent, double budget) {
    return Row(
      children: [
        Icon(Ionicons.calculator_outline, size: 14.sp, color: Colors.grey),
        SizedBox(width: 10.w),

        const Expanded(
          child: WidgetText(
            text: "Total Monthly Spending",
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),

        Row(
          children: [
            WidgetText(
              text: "₱${spent.toInt()}",
              fontWeight: FontWeight.bold,
              fontSize: 14,
              textColor: spent > budget ? Colors.red : AppColors.primary,
            ),
            WidgetText(
              text: " / ₱${budget.toInt()}",
              fontSize: 13.sp,
              textColor: Colors.grey,
            ),
          ],
        ),
      ],
    );
  }

  Color _getCategoryColor(String name) {
    final List<Color> colors = [
      Colors.deepPurple,
      Colors.blue,
      Colors.orange,
      Colors.green,
      Colors.pink,
      Colors.cyan,
    ];
    return colors[name.length % colors.length];
  }

  Widget _buildAICoachCard(String tip) {
    return Container(
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: Colors.deepPurple.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: Colors.deepPurple.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Ionicons.sparkles, color: Colors.deepPurple, size: 18),
              SizedBox(width: 8.w),
              WidgetText(
                text: "SpendSmart AI",
                fontWeight: FontWeight.bold,
                textColor: Colors.deepPurple,
                fontSize: 12.sp,
              ),
            ],
          ),
          SizedBox(height: 12.h),
          WidgetText(
            text: "\"$tip\"",
            fontSize: 14.sp,
            fontStyle: FontStyle.italic,
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.only(bottom: 12.h),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.r),
        side: BorderSide(color: Colors.grey.withValues(alpha: 0.1)),
      ),
      child: ListTile(
        leading: Container(
          padding: EdgeInsets.all(8.w),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 22.sp),
        ),
        title: WidgetText(
          text: title,
          fontWeight: FontWeight.bold,
          fontSize: 13.sp,
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(
            fontSize: 11.sp,
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        trailing: Icon(
          Icons.chevron_right,
          size: 18,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 40.h),
        child: const WidgetText(
          text: "No spending data yet. Add envelopes to see insights!",
          textColor: Colors.grey,
        ),
      ),
    );
  }
}
