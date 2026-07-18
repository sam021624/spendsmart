import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/providers/balance_provider.dart';
import 'package:spendsmart/providers/bill_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/services/ai_service.dart';
import 'package:spendsmart/views/insights/insights_controller.dart';
import 'package:spendsmart/views/insights/widgets/transaction_history_widget.dart';
import 'package:spendsmart/services/export_service.dart';
import 'package:spendsmart/services/goal_service.dart';
import 'package:spendsmart/views/goal/widgets/goal_modals.dart';

enum _DatePeriod { daily, weekly, monthly }

extension _DatePeriodLabel on _DatePeriod {
  String get label {
    switch (this) {
      case _DatePeriod.daily:
        return 'Today';
      case _DatePeriod.weekly:
        return 'This Week';
      case _DatePeriod.monthly:
        return 'This Month';
    }
  }

  DateTime get startDate {
    final now = DateTime.now();
    switch (this) {
      case _DatePeriod.daily:
        return DateTime(now.year, now.month, now.day);
      case _DatePeriod.weekly:
        final weekday = now.weekday; // Monday = 1
        return DateTime(now.year, now.month, now.day - (weekday - 1));
      case _DatePeriod.monthly:
        return DateTime(now.year, now.month, 1);
    }
  }
}

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  bool isPieChart = true;
  _DatePeriod _selectedPeriod = _DatePeriod.monthly;

  Future<void> _exportTransactions() async {
    final transactionsAsync = ref.read(allWalletTransactionsProvider);
    final transactions = transactionsAsync.value;

    if (transactions == null || transactions.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No transactions to export')),
        );
      }
      return;
    }

    // Filter by selected period
    final filtered = transactions
        .where((t) => !t.transaction.date.isBefore(_selectedPeriod.startDate))
        .toList();

    if (filtered.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No transactions for ${_selectedPeriod.label}'),
          ),
        );
      }
      return;
    }

    await ExportService.exportTransactionsToCSV(
      transactions: filtered,
      periodLabel: _selectedPeriod.label,
    );
  }

  @override
  Widget build(BuildContext context) {
    final envelopesAsync = ref.watch(envelopesStreamProvider);
    final billsAsync = ref.watch(allBillsStreamProvider);
    final goalsAsync = ref.watch(goalsStreamProvider);
    final aiTipAsync = ref.watch(aiTipProvider);
    final suggestionsState = ref.watch(insightsControllerProvider);
    final controller = ref.read(insightsControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(
          text: "AI Insights",
          fontWeight: FontWeight.bold,
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          final transactions =
              ref.read(allTransactionsStreamProvider).value ?? [];
          await Future.wait([
            ref.read(aiTipProvider.notifier).fetchNewTip(transactions),
            ref.read(insightsControllerProvider.notifier).loadSuggestions(),
          ]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(16.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              aiTipAsync.when(
                data: (tip) => _buildAICoachCard(tip),
                loading: () => _buildAICoachCard("Analyzing your budget..."),
                error: (e, _) =>
                    _buildAICoachCard("Stay focused on your goals!"),
              ),

              SizedBox(height: 16.h),

              // Date period filter
              Row(
                children: _DatePeriod.values.map((period) {
                  final isSelected = _selectedPeriod == period;
                  return Padding(
                    padding: EdgeInsets.only(right: 8.w),
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedPeriod = period),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 14.w, vertical: 8.h),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary
                              : Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(20.r),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : Colors.grey.withValues(alpha: 0.3),
                          ),
                        ),
                        child: WidgetText(
                          text: period.label,
                          fontSize: 12.sp,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.normal,
                          textColor: isSelected ? Colors.white : null,
                        ),
                      ),
                    ),
                  );
                }).toList(),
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
                  final totalBalance = ref.watch(totalAvailableProvider);
                  final savings = user?.totalSavings ?? 0.0;
                  if (totalBalance <= 0 && envelopes.isEmpty) {
                    return _buildEmptyState(
                      "No budget data yet. Add a wallet and create envelopes to see allocation.",
                    );
                  }
                  if (envelopes.isEmpty) {
                    return _buildEmptyState(
                      "Create envelopes to see how your budget is allocated.",
                    );
                  }
                  return _buildBudgetAllocationChart(
                    envelopes,
                    totalBalance,
                    savings,
                  );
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
                    if (!suggestionsState.isLoaded &&
                        !suggestionsState.isLoading) {
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => controller.loadSuggestions(),
                      );
                    }

                    if (suggestionsState.isLoading) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    if (suggestionsState.suggestions.isEmpty) {
                      // Show emergency fund suggestion if user has no goals
                      final goals = goalsAsync.value ?? [];
                      if (goals.isEmpty) {
                        return Column(
                          children: [
                            _buildActionCard(
                              title: "Start an Emergency Fund",
                              subtitle:
                                  "Financial experts recommend 3-6 months of expenses saved. Set a goal to get started.",
                              icon: Ionicons.shield_checkmark_outline,
                              color: Colors.orange,
                              actionLabel: "Create Goal",
                              onAction: () =>
                                  showCreateGoalModal(context, ref),
                            ),
                            _buildActionCard(
                              title: suggestionsState.rateLimited
                                  ? "AI suggestions unavailable"
                                  : "Budget is Healthy",
                              subtitle: suggestionsState.rateLimited
                                  ? "Free AI limit reached. Try again later."
                                  : "You're on track this month!",
                              icon: suggestionsState.rateLimited
                                  ? Ionicons.time_outline
                                  : Ionicons.checkmark_done_circle,
                              color: suggestionsState.rateLimited
                                  ? Colors.grey
                                  : Colors.green,
                              actionLabel: null,
                              onAction: null,
                            ),
                          ],
                        );
                      }

                      return _buildActionCard(
                        title: suggestionsState.rateLimited
                            ? "AI suggestions unavailable"
                            : "Budget is Healthy",
                        subtitle: suggestionsState.rateLimited
                            ? "Free AI limit reached. Try again later."
                            : "You're on track this month!",
                        icon: suggestionsState.rateLimited
                            ? Ionicons.time_outline
                            : Ionicons.checkmark_done_circle,
                        color: suggestionsState.rateLimited
                            ? Colors.grey
                            : Colors.green,
                        actionLabel: null,
                        onAction: null,
                      );
                    }

                    final suggestionCards = <Widget>[];

                        // Show emergency fund suggestion if no goals exist
                        if ((goalsAsync.value ?? []).isEmpty) {
                          suggestionCards.add(_buildActionCard(
                            title: "Start an Emergency Fund",
                            subtitle:
                                "Financial experts recommend 3-6 months of expenses saved. Set a goal to get started.",
                            icon: Ionicons.shield_checkmark_outline,
                            color: Colors.orange,
                            actionLabel: "Create Goal",
                            onAction: () =>
                                showCreateGoalModal(context, ref),
                          ));
                        }

                        for (final s in suggestionsState.suggestions) {
                        final actionType = s['actionType'] as String? ?? 'none';
                        final color = _colorFromString(
                          s['color'] as String? ?? 'blue',
                        );
                        final billId = s['b llId'] as String?;
                        final envelopeId = s['envelopeId'] as String?;
                        final amount = (s['amount'] as num?)?.toDouble();

                        VoidCallback? onAction;
                        if (actionType == 'pay_bill' && billId != null) {
                          final matches = bills.where((b) => b.id == billId);
                          if (matches.isNotEmpty) {
                            onAction = () =>
                                controller.markBillPaid(matches.first, context);
                          }
                        } else if (actionType == 'reallocate' &&
                            envelopeId != null &&
                            amount != null) {
                          final matches = envelopes.where(
                            (e) => e.id == envelopeId,
                          );
                          if (matches.isNotEmpty) {
                            onAction = () => controller.reallocateToEnvelope(
                              matches.first,
                              amount,
                              context,
                            );
                          }
                        } else if (actionType == 'move_to_vault' &&
                            amount != null) {
                          onAction = () =>
                              controller.moveToVault(amount, context);
                        } else if (actionType == 'remaining_to_vault' &&
                            envelopeId != null) {
                          final matches = envelopes.where(
                            (e) => e.id == envelopeId && e.remainingAmount > 0,
                          );
                          if (matches.isNotEmpty) {
                            onAction = () => controller.moveRemainingToVault(
                              matches.first,
                              context,
                            );
                          }
                        } else if (actionType == 'savings_to_envelope' &&
                            envelopeId != null &&
                            amount != null) {
                          final matches = envelopes.where(
                            (e) => e.id == envelopeId,
                          );
                          if (matches.isNotEmpty) {
                            onAction = () => controller.savingsToEnvelope(
                              matches.first,
                              amount,
                              context,
                            );
                          }
                        }

                        suggestionCards.add(_buildActionCard(
                          title: s['title'] as String? ?? '',
                          subtitle: s['subtitle'] as String? ?? '',
                          icon: _iconFromAction(actionType),
                          color: color,
                          actionLabel: s['actionLabel'] as String?,
                          onAction: onAction,
                        ));
                        }

                        return Column(children: suggestionCards);
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => const SizedBox(),
                ),
                loading: () => const SizedBox(),
                error: (e, _) => const SizedBox(),
              ),

              SizedBox(height: 24.h),

              // Transaction History
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const WidgetText(
                    text: "Recent Transactions",
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                  IconButton(
                    onPressed: () => _exportTransactions(),
                    icon: Icon(
                      Ionicons.download_outline,
                      size: 20.sp,
                      color: AppColors.primary,
                    ),
                    tooltip: 'Export to CSV',
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              TransactionHistoryWidget(startDate: _selectedPeriod.startDate),
            ],
          ),
        ),
      ),
    );
  }

  // ── Chart Widgets ──────────────────────────────────────────────────────────

  Widget _buildSpendingPieChart(List<EnvelopeModel> envelopes) {
    final totalBudget = envelopes.fold(0.0, (s, e) => s + e.budgetAmount);
    final totalRemaining = envelopes.fold(0.0, (s, e) => s + e.remainingAmount);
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
                final spent = (e.budgetAmount - e.remainingAmount).clamp(
                  0.0,
                  double.infinity,
                );
                return BarChartGroupData(
                  x: entry.key,
                  showingTooltipIndicators: [0],
                  barRods: [
                    BarChartRodData(
                      toY: spent,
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
                  getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                      BarTooltipItem(
                        formatPesoInt(rod.toY),
                        TextStyle(
                          color: _getCategoryColor(envelopes[groupIndex].name),
                          fontWeight: FontWeight.bold,
                          fontSize: 10.sp,
                        ),
                      ),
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
    final totalBudget = envelopes.fold(0.0, (s, e) => s + e.budgetAmount);
    final totalRemaining = envelopes.fold(0.0, (s, e) => s + e.remainingAmount);
    return Padding(
      padding: EdgeInsets.only(top: 8.h),
      child: Column(
        children: [
          ...envelopes.map((e) => _buildLegendItem(e, totalBudget)),
          _buildUnusedLegendItem(totalRemaining, totalBudget),
          _buildTotalRow(totalBudget - totalRemaining, totalBudget),
        ],
      ),
    );
  }

  Widget _buildLegendItem(EnvelopeModel e, double totalBudget) {
    final spent = e.budgetAmount - e.remainingAmount;
    final pct = totalBudget > 0 ? (spent / totalBudget * 100).toInt() : 0;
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
          WidgetText(text: "$pct%  ", fontSize: 12.sp, textColor: Colors.grey),
          WidgetText(
            text: formatPeso(spent),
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
    );
  }

  Widget _buildUnusedLegendItem(double remaining, double totalBudget) {
    final pct = totalBudget > 0 ? (remaining / totalBudget * 100).toInt() : 0;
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
          WidgetText(text: "$pct%  ", fontSize: 12.sp, textColor: Colors.grey),
          WidgetText(
            text: formatPeso(remaining),
            fontSize: 13.sp,
            fontWeight: FontWeight.bold,
            textColor: Colors.grey,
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
        WidgetText(
          text: formatPeso(spent),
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
    );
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
    void addSection(Color color, double value) {
      if (value <= 0) return;
      sections.add(
        PieChartSectionData(
          color: color,
          value: value,
          title: "${((value / income) * 100).toStringAsFixed(0)}%",
          radius: 50.r,
          titleStyle: TextStyle(
            fontSize: 10.sp,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      );
    }

    addSection(Colors.blue, needsBudget);
    addSection(Colors.orange, wantsBudget);
    addSection(Colors.green, savings);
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
        _legendRow(Colors.blue, "Needs", needsBudget, income),
        _legendRow(Colors.orange, "Wants", wantsBudget, income),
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
            text: formatPeso(amount),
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
                  if (actionLabel != null && onAction != null) ...[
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

  Color _getCategoryColor(String name) {
    const colors = [
      Colors.deepPurple,
      Colors.blue,
      Colors.orange,
      Colors.green,
      Colors.pink,
      Colors.cyan,
    ];
    return colors[name.length % colors.length];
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
      case 'remaining_to_vault':
        return Ionicons.arrow_up_circle_outline;
      case 'savings_to_envelope':
        return Ionicons.arrow_down_circle_outline;
      default:
        return Ionicons.checkmark_done_circle;
    }
  }
}
