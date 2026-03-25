import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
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
    double totalSpent = envelopes.fold(
      0,
      (sum, e) => sum + (e.budgetAmount - e.remainingAmount),
    );

    return Column(
      children: [
        SizedBox(
          height: 180.h,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 40.r,
              sections: envelopes.map((e) {
                final spent = e.budgetAmount - e.remainingAmount;
                final value = spent > 0 ? spent : 0.1;
                return PieChartSectionData(
                  color: _getCategoryColor(e.name),
                  value: value,
                  title: spent > 0
                      ? "${((spent / totalSpent) * 100).toStringAsFixed(0)}%"
                      : "",
                  radius: 50.r,
                  titleStyle: TextStyle(
                    fontSize: 10.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        _buildLegend(envelopes),
      ],
    );
  }

  Widget _buildSpendingBarChart(List<EnvelopeModel> envelopes) {
    return Column(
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
                  1.2,
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                show: true,
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      if (value.toInt() >= 0 &&
                          value.toInt() < envelopes.length) {
                        return Padding(
                          padding: EdgeInsets.only(top: 8.h),
                          child: WidgetText(
                            text: envelopes[value.toInt()].name,
                            fontSize: 10.sp,
                            textColor: Colors.grey,
                          ),
                        );
                      }
                      return const SizedBox();
                    },
                    reservedSize: 30,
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
                final spent =
                    entry.value.budgetAmount - entry.value.remainingAmount;
                final displaySpent = spent <= 0
                    ? (entry.value.budgetAmount * 0.05)
                    : spent;

                return BarChartGroupData(
                  x: entry.key,
                  barRods: [
                    BarChartRodData(
                      toY: displaySpent,
                      color: _getCategoryColor(entry.value.name),
                      width: 25.w,
                      borderRadius: BorderRadius.circular(6.r),
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: entry.value.budgetAmount,
                        color: Colors.grey.withOpacity(0.1),
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
        SizedBox(height: 10.h),
        _buildLegend(envelopes),
      ],
    );
  }

  Widget _buildLegend(List<EnvelopeModel> envelopes) {
    return Padding(
      padding: EdgeInsets.only(top: 16.h),
      child: Wrap(
        spacing: 12.w,
        runSpacing: 8.h,
        children: envelopes.map((e) => _buildLegendItem(e.name)).toList(),
      ),
    );
  }

  Widget _buildLegendItem(String name) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10.w,
          height: 10.w,
          decoration: BoxDecoration(
            color: _getCategoryColor(name),
            shape: BoxShape.circle,
          ),
        ),
        SizedBox(width: 6.w),
        WidgetText(text: name, fontSize: 11.sp),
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
        color: Colors.deepPurple.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: Colors.deepPurple.withOpacity(0.2)),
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
        side: BorderSide(color: Colors.grey.withOpacity(0.1)),
      ),
      child: ListTile(
        leading: Container(
          padding: EdgeInsets.all(8.w),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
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
          style: TextStyle(fontSize: 11.sp, color: Colors.grey[600]),
        ),
        trailing: const Icon(Icons.chevron_right, size: 18, color: Colors.grey),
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
