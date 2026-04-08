import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/bill_model.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/providers/balance_provider.dart';
import 'package:spendsmart/providers/bill_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/services/ai_service.dart';
import 'package:spendsmart/services/goal_service.dart';
import 'package:spendsmart/views/envelope/widgets/subscription_modal.dart';

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  bool isPieChart = true;
  List<Map<String, dynamic>> _aiSuggestions = [];
  bool _loadingSuggestions = false;
  bool _suggestionsLoaded = false;
  bool _actionInProgress = false;

  Future<void> _loadAISuggestions() async {
    if (_loadingSuggestions) return;
    setState(() {
      _loadingSuggestions = true;
      _suggestionsLoaded = false;
    });
    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'getSmartSuggestions',
      );
      final result = await callable.call();
      final data = result.data as Map<String, dynamic>;
      final list = (data['suggestions'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      if (mounted) {
        setState(() {
          _aiSuggestions = list;
          _suggestionsLoaded = true;
        });
      }
    } catch (e) {
      debugPrint('Smart suggestions error: $e');
      if (mounted) setState(() => _suggestionsLoaded = true);
    } finally {
      if (mounted) setState(() => _loadingSuggestions = false);
    }
  }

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
              text: "Budget Allocation",
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
            SizedBox(height: 8.h),

            envelopesAsync.when(
              data: (envelopes) {
                final user = ref.watch(userDataProvider).value;
                final income = user?.monthlyIncome ?? 0.0;
                final savings = user?.totalSavings ?? 0.0;
                if (income <= 0 && envelopes.isEmpty)
                  return _buildEmptyState(
                    "No budget data yet. Set your monthly income and add envelopes to see allocation.",
                  );
                if (income <= 0)
                  return _buildEmptyState(
                    "Set your monthly income in the Profile screen to see budget allocation.",
                  );
                return _buildBudgetAllocationChart(envelopes, income, savings);
              },
              loading: () => const SizedBox(),
              error: (_, __) => const SizedBox(),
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
                  final isPremium =
                      ref.watch(userDataProvider).value?.isPremium ?? false;

                  if (!isPremium) return _buildUpgradePrompt();

                  if (!_suggestionsLoaded && !_loadingSuggestions) {
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => _loadAISuggestions(),
                    );
                  }

                  if (_loadingSuggestions) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  if (_aiSuggestions.isEmpty) {
                    return _buildActionCard(
                      title: "Budget is Healthy",
                      subtitle: "You're on track this month!",
                      icon: Ionicons.checkmark_done_circle,
                      color: Colors.green,
                      actionLabel: null,
                      onAction: null,
                    );
                  }

                  return Column(
                    children: _aiSuggestions.map((s) {
                      final actionType = s['actionType'] as String? ?? 'none';
                      final color = _colorFromString(
                        s['color'] as String? ?? 'blue',
                      );
                      final billId = s['billId'] as String?;
                      final envelopeId = s['envelopeId'] as String?;
                      final amount = (s['amount'] as num?)?.toDouble();

                      VoidCallback? onAction;
                      if (actionType == 'pay_bill' && billId != null) {
                        final matches = bills.where((b) => b.id == billId);
                        if (matches.isNotEmpty) {
                          onAction = () => _markBillPaid(matches.first);
                        }
                      } else if (actionType == 'reallocate' &&
                          envelopeId != null &&
                          amount != null) {
                        final matches = envelopes.where(
                          (e) => e.id == envelopeId,
                        );
                        if (matches.isNotEmpty) {
                          onAction = () =>
                              _reallocateToEnvelope(matches.first, amount);
                        }
                      } else if (actionType == 'move_to_vault' &&
                          amount != null) {
                        onAction = () => _moveToVault(amount);
                      }

                      return _buildActionCard(
                        title: s['title'] as String? ?? '',
                        subtitle: s['subtitle'] as String? ?? '',
                        icon: _iconFromAction(actionType),
                        color: color,
                        actionLabel: s['actionLabel'] as String?,
                        onAction: onAction,
                      );
                    }).toList(),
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
                      "${formatPesoInt(rod.toY)}",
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
                text: "${formatPeso(spent)}",
                fontSize: 13.sp,
                fontWeight: FontWeight.bold,
                textColor: spent >= e.budgetAmount
                    ? Colors.red
                    : Theme.of(context).colorScheme.onSurface,
              ),
              WidgetText(
                text: " / ${formatPeso(e.budgetAmount)}",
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
                text: "${formatPeso(remaining)}",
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
              text: "${formatPeso(spent)}",
              fontWeight: FontWeight.bold,
              fontSize: 14,
              textColor: spent > budget ? Colors.red : AppColors.primary,
            ),
            WidgetText(
              text: " / ${formatPeso(budget)}",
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

  Widget _buildBudgetAllocationChart(
    List<EnvelopeModel> envelopes,
    double income,
    double savings,
  ) {
    final needsBudget = envelopes
        .where(
          (e) =>
              e.category == 'Needs' || e.category == 'Need' || e.type == 'bill',
        )
        .fold(0.0, (s, e) => s + e.budgetAmount);
    final wantsBudget = envelopes
        .where((e) => e.category == 'Wants' || e.category == 'Want')
        .fold(0.0, (s, e) => s + e.budgetAmount);
    final unallocated = (income - needsBudget - wantsBudget - savings).clamp(
      0.0,
      income,
    );

    final sections = <PieChartSectionData>[];
    if (needsBudget > 0) {
      sections.add(
        PieChartSectionData(
          color: Colors.blue,
          value: needsBudget,
          title: "${((needsBudget / income) * 100).toStringAsFixed(0)}%",
          radius: 50.r,
          titleStyle: TextStyle(
            fontSize: 10.sp,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      );
    }
    if (wantsBudget > 0) {
      sections.add(
        PieChartSectionData(
          color: Colors.orange,
          value: wantsBudget,
          title: "${((wantsBudget / income) * 100).toStringAsFixed(0)}%",
          radius: 50.r,
          titleStyle: TextStyle(
            fontSize: 10.sp,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      );
    }
    if (savings > 0) {
      sections.add(
        PieChartSectionData(
          color: Colors.green,
          value: savings,
          title: "${((savings / income) * 100).toStringAsFixed(0)}%",
          radius: 50.r,
          titleStyle: TextStyle(
            fontSize: 10.sp,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      );
    }
    if (unallocated > 0) {
      sections.add(
        PieChartSectionData(
          color: Colors.grey.withValues(alpha: 0.3),
          value: unallocated,
          title: "${((unallocated / income) * 100).toStringAsFixed(0)}%",
          radius: 45.r,
          titleStyle: TextStyle(fontSize: 10.sp, color: Colors.grey),
        ),
      );
    }

    if (sections.isEmpty) return const SizedBox();

    return Column(
      children: [
        SizedBox(
          height: 180.h,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 40.r,
              sections: sections,
            ),
          ),
        ),
        SizedBox(height: 12.h),
        _buildAllocationLegend(
          needsBudget,
          wantsBudget,
          savings,
          unallocated,
          income,
        ),
      ],
    );
  }

  Widget _buildAllocationLegend(
    double needs,
    double wants,
    double savings,
    double unallocated,
    double income,
  ) {
    return Column(
      children: [
        _legendRow(Colors.blue, "Needs", needs, income),
        _legendRow(Colors.orange, "Wants", wants, income),
        _legendRow(Colors.green, "Savings", savings, income),
        if (unallocated > 0)
          _legendRow(Colors.grey, "Unallocated", unallocated, income),
      ],
    );
  }

  Widget _legendRow(Color color, String label, double amount, double income) {
    final pct = income > 0 ? (amount / income * 100).toStringAsFixed(1) : "0";
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4.h),
      child: Row(
        children: [
          Container(
            width: 10.w,
            height: 10.w,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: WidgetText(text: label, fontSize: 13.sp),
          ),
          WidgetText(text: "$pct%  ", fontSize: 12.sp, textColor: Colors.grey),
          WidgetText(
            text: "${formatPeso(amount)}",
            fontSize: 13.sp,
            fontWeight: FontWeight.bold,
          ),
        ],
      ),
    );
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

  Color _colorFromString(String c) {
    switch (c) {
      case 'red':
        return Colors.redAccent;
      case 'orange':
        return Colors.orange;
      case 'green':
        return Colors.green;
      default:
        return Colors.blue;
    }
  }

  IconData _iconFromAction(String actionType) {
    switch (actionType) {
      case 'pay_bill':
        return Ionicons.alert_circle;
      case 'reallocate':
        return Ionicons.trending_down;
      case 'move_to_vault':
        return Ionicons.trending_up;
      default:
        return Ionicons.checkmark_done_circle;
    }
  }

  Widget _buildActionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required String? actionLabel,
    required VoidCallback? onAction,
  }) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.only(bottom: 12.h),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.r),
        side: BorderSide(color: Colors.grey.withValues(alpha: 0.1)),
      ),
      child: Padding(
        padding: EdgeInsets.all(12.w),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(8.w),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 22.sp),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WidgetText(
                    text: title,
                    fontWeight: FontWeight.bold,
                    fontSize: 13.sp,
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  if (actionLabel != null) ...[
                    SizedBox(height: 8.h),
                    GestureDetector(
                      onTap: onAction,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 6.h,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20.r),
                          border: Border.all(
                            color: color.withValues(alpha: 0.4),
                          ),
                        ),
                        child: WidgetText(
                          text: actionLabel,
                          fontSize: 11.sp,
                          textColor: color,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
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

  Widget _buildUpgradePrompt() {
    return GestureDetector(
      onTap: () => handleGoPremium(context),
      child: Card(
        elevation: 0,
        margin: EdgeInsets.only(bottom: 12.h),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
          side: BorderSide(color: Colors.amber.withValues(alpha: 0.3)),
        ),
        child: Padding(
          padding: EdgeInsets.all(16.w),
          child: Row(
            spacing: 12.w,
            children: [
              Icon(Ionicons.star, color: Colors.amber, size: 24.sp),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WidgetText(
                      text: "Premium Feature",
                      fontWeight: FontWeight.bold,
                      fontSize: 13.sp,
                    ),
                    WidgetText(
                      text:
                          "Upgrade to Premium to unlock actionable smart suggestions.",
                      fontSize: 11.sp,
                      textColor: Colors.grey,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _markBillPaid(BillModel bill) async {
    if (_actionInProgress) return;
    setState(() => _actionInProgress = true);
    final service = ref.read(billServiceProvider);
    if (service == null) {
      setState(() => _actionInProgress = false);
      return;
    }
    try {
      await service.payBill(bill: bill);
      if (mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: "${bill.name} marked as paid!",
        );
        await _loadAISuggestions();
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(context: context, message: "Error: $e");
      }
    } finally {
      if (mounted) setState(() => _actionInProgress = false);
    }
  }

  Future<void> _reallocateToEnvelope(
    EnvelopeModel envelope,
    double amount,
  ) async {
    if (_actionInProgress) return;
    setState(() => _actionInProgress = true);
    final service = ref.read(envelopeServiceProvider);
    if (service == null) {
      setState(() => _actionInProgress = false);
      return;
    }
    final unallocated = ref.read(unallocatedBalanceProvider);
    final toAdd = amount > unallocated ? unallocated : amount;
    if (toAdd <= 0) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: "No unallocated funds available.",
        );
      }
      setState(() => _actionInProgress = false);
      return;
    }
    try {
      await service.updateEnvelopeBudget(
        id: envelope.id,
        newBudget: envelope.budgetAmount + toAdd,
        newRemaining: envelope.remainingAmount + toAdd,
      );
      if (mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: "${formatPesoInt(toAdd)} added to ${envelope.name}!",
        );
        await _loadAISuggestions();
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(context: context, message: "Error: $e");
      }
    } finally {
      if (mounted) setState(() => _actionInProgress = false);
    }
  }

  Future<void> _moveToVault(double amount) async {
    if (_actionInProgress) return;
    setState(() => _actionInProgress = true);
    final goalService = ref.read(goalServiceProvider);
    if (goalService == null) {
      setState(() => _actionInProgress = false);
      return;
    }
    try {
      await goalService.updateGlobalSavings(amount);
      if (mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: "${formatPesoInt(amount)} moved to your savings vault!",
        );
        await _loadAISuggestions();
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(context: context, message: "Error: $e");
      }
    } finally {
      if (mounted) setState(() => _actionInProgress = false);
    }
  }

  Widget _buildEmptyState([
    String message = "No spending data yet. Add envelopes to see insights!",
  ]) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 40.h),
        child: WidgetText(
          text: message,
          textColor: Colors.grey,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
