import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/models/transaction_model.dart';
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

  DateTime get endDate {
    final start = startDate;
    switch (this) {
      case _DatePeriod.daily:
        return start.add(const Duration(days: 1));
      case _DatePeriod.weekly:
        return start.add(const Duration(days: 7));
      case _DatePeriod.monthly:
        return DateTime(start.year, start.month + 1);
    }
  }

  bool contains(DateTime date) {
    return !date.isBefore(startDate) && date.isBefore(endDate);
  }
}

class _SpendingItem {
  const _SpendingItem({required this.envelope, required this.amount});

  final EnvelopeModel envelope;
  final double amount;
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
    final spendingTransactionsAsync = ref.watch(allTransactionsStreamProvider);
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
                          horizontal: 14.w,
                          vertical: 8.h,
                        ),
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
                  return spendingTransactionsAsync.when(
                    data: (transactions) {
                      final spendingItems = _buildSpendingItems(
                        envelopes,
                        transactions,
                      );
                      if (spendingItems.every((item) => item.amount <= 0)) {
                        return _buildEmptyState(
                          'No spending recorded for ${_selectedPeriod.label.toLowerCase()}.',
                        );
                      }
                      return isPieChart
                          ? _buildSpendingPieChart(spendingItems)
                          : _buildSpendingBarChart(spendingItems);
                    },
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, __) =>
                        _buildEmptyState('Could not load spending data.'),
                  );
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
                  final savings = (goalsAsync.value ?? []).fold<double>(
                    0,
                    (total, goal) => total + goal.currentAmount,
                  );
                  if (envelopes.isEmpty && savings <= 0) {
                    return _buildEmptyState(
                      "Create envelopes or add money to a goal to see allocation.",
                    );
                  }
                  return _buildBudgetAllocationChart(envelopes, savings);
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
                              onAction: () => showCreateGoalModal(context, ref),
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
                      suggestionCards.add(
                        _buildActionCard(
                          title: "Start an Emergency Fund",
                          subtitle:
                              "Financial experts recommend 3-6 months of expenses saved. Set a goal to get started.",
                          icon: Ionicons.shield_checkmark_outline,
                          color: Colors.orange,
                          actionLabel: "Create Goal",
                          onAction: () => showCreateGoalModal(context, ref),
                        ),
                      );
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

                      suggestionCards.add(
                        _buildActionCard(
                          title: s['title'] as String? ?? '',
                          subtitle: s['subtitle'] as String? ?? '',
                          icon: _iconFromAction(actionType),
                          color: color,
                          actionLabel: s['actionLabel'] as String?,
                          onAction: onAction,
                        ),
                      );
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

  List<_SpendingItem> _buildSpendingItems(
    List<EnvelopeModel> envelopes,
    List<TransactionModel> transactions,
  ) {
    if (_selectedPeriod == _DatePeriod.monthly) {
      return [
        for (final envelope in envelopes)
          _SpendingItem(
            envelope: envelope,
            amount: (envelope.budgetAmount - envelope.remainingAmount)
                .clamp(0.0, double.infinity)
                .toDouble(),
          ),
      ];
    }

    final totalsByEnvelope = <String, double>{};
    final envelopeIds = envelopes.map((envelope) => envelope.id).toSet();
    for (final transaction in transactions) {
      final envelopeId = transaction.envelopeId;
      if (envelopeId == null ||
          !envelopeIds.contains(envelopeId) ||
          !_selectedPeriod.contains(transaction.date)) {
        continue;
      }
      totalsByEnvelope.update(
        envelopeId,
        (total) => total + transaction.amount,
        ifAbsent: () => transaction.amount,
      );
    }

    return [
      for (final envelope in envelopes)
        _SpendingItem(
          envelope: envelope,
          amount: totalsByEnvelope[envelope.id] ?? 0,
        ),
    ];
  }

  Widget _buildSpendingPieChart(List<_SpendingItem> items) {
    final totalBudget = items.fold<double>(
      0,
      (total, item) => total + item.envelope.budgetAmount,
    );
    final totalSpent = items.fold<double>(
      0,
      (total, item) => total + item.amount,
    );
    final unusedBudget = (totalBudget - totalSpent)
        .clamp(0.0, double.infinity)
        .toDouble();

    return Column(
      children: [
        SizedBox(
          height: 180.h,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 40.r,
              sections: [
                ...items
                    .where((item) => item.amount > 0)
                    .map(
                      (item) => PieChartSectionData(
                        color: _getCategoryColor(item.envelope.name),
                        value: item.amount,
                        title:
                            '${((item.amount / totalBudget) * 100).toStringAsFixed(0)}%',
                        radius: 50.r,
                        titleStyle: TextStyle(
                          fontSize: 10.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                if (unusedBudget > 0)
                  PieChartSectionData(
                    color: Colors.grey.withValues(alpha: 0.2),
                    value: unusedBudget,
                    title:
                        '${((unusedBudget / totalBudget) * 100).toStringAsFixed(0)}%',
                    radius: 45.r,
                    titleStyle: TextStyle(fontSize: 10.sp, color: Colors.grey),
                  ),
              ],
            ),
          ),
        ),
        _buildLegend(items, totalBudget, totalSpent, unusedBudget),
      ],
    );
  }

  Widget _buildSpendingBarChart(List<_SpendingItem> items) {
    final totalBudget = items.fold<double>(
      0,
      (total, item) => total + item.envelope.budgetAmount,
    );
    final totalSpent = items.fold<double>(
      0,
      (total, item) => total + item.amount,
    );
    final unusedBudget = (totalBudget - totalSpent)
        .clamp(0.0, double.infinity)
        .toDouble();
    final maxBudget = items.fold<double>(
      0,
      (max, item) =>
          item.envelope.budgetAmount > max ? item.envelope.budgetAmount : max,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 250.h,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: maxBudget * 1.3,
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
                      if (index < 0 || index >= items.length) {
                        return const SizedBox();
                      }
                      return Padding(
                        padding: EdgeInsets.only(top: 10.h),
                        child: WidgetText(
                          text: items[index].envelope.name,
                          fontSize: 9.sp,
                          textColor: Colors.grey,
                        ),
                      );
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
              barGroups: items.asMap().entries.map((entry) {
                final item = entry.value;
                return BarChartGroupData(
                  x: entry.key,
                  showingTooltipIndicators: [0],
                  barRods: [
                    BarChartRodData(
                      toY: item.amount,
                      color: _getCategoryColor(item.envelope.name),
                      width: 22.w,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(6.r),
                        topRight: Radius.circular(6.r),
                      ),
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: item.envelope.budgetAmount,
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
                          color: _getCategoryColor(
                            items[groupIndex].envelope.name,
                          ),
                          fontWeight: FontWeight.bold,
                          fontSize: 10.sp,
                        ),
                      ),
                ),
              ),
            ),
          ),
        ),
        _buildLegend(items, totalBudget, totalSpent, unusedBudget),
      ],
    );
  }

  Widget _buildLegend(
    List<_SpendingItem> items,
    double totalBudget,
    double totalSpent,
    double unusedBudget,
  ) {
    return Padding(
      padding: EdgeInsets.only(top: 8.h),
      child: Column(
        children: [
          ...items.map((item) => _buildLegendItem(item, totalBudget)),
          _buildUnusedLegendItem(unusedBudget, totalBudget),
          _buildTotalRow(totalSpent, totalBudget),
        ],
      ),
    );
  }

  Widget _buildLegendItem(_SpendingItem item, double totalBudget) {
    final percent = totalBudget > 0
        ? (item.amount / totalBudget * 100).toInt()
        : 0;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6.h),
      child: Row(
        children: [
          Container(
            width: 10.w,
            height: 10.w,
            decoration: BoxDecoration(
              color: _getCategoryColor(item.envelope.name),
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: WidgetText(
              text: item.envelope.name,
              fontSize: 13.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
          WidgetText(
            text: '$percent%  ',
            fontSize: 12.sp,
            textColor: Colors.grey,
          ),
          WidgetText(
            text: formatPeso(item.amount),
            fontSize: 13.sp,
            fontWeight: FontWeight.bold,
            textColor:
                item.amount >= item.envelope.budgetAmount &&
                    item.envelope.budgetAmount > 0
                ? Colors.red
                : Theme.of(context).colorScheme.onSurface,
          ),
          WidgetText(
            text: ' / ${formatPeso(item.envelope.budgetAmount)}',
            fontSize: 12.sp,
            textColor: Colors.grey,
          ),
        ],
      ),
    );
  }

  Widget _buildUnusedLegendItem(double unusedBudget, double totalBudget) {
    final percent = totalBudget > 0
        ? (unusedBudget / totalBudget * 100).toInt()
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
          const Expanded(
            child: WidgetText(
              text: 'Unused Budget',
              fontSize: 13,
              textColor: Colors.grey,
            ),
          ),
          WidgetText(
            text: '$percent%  ',
            fontSize: 12.sp,
            textColor: Colors.grey,
          ),
          WidgetText(
            text: formatPeso(unusedBudget),
            fontSize: 13.sp,
            fontWeight: FontWeight.bold,
            textColor: Colors.grey,
          ),
        ],
      ),
    );
  }

  Widget _buildTotalRow(double spent, double budget) {
    final label = _selectedPeriod == _DatePeriod.monthly
        ? 'Total Monthly Spending'
        : 'Total ${_selectedPeriod.label} Spending';
    return Row(
      children: [
        Icon(Ionicons.calculator_outline, size: 14.sp, color: Colors.grey),
        SizedBox(width: 10.w),
        Expanded(
          child: WidgetText(
            text: label,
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
          text: ' / ${formatPeso(budget)}',
          fontSize: 13.sp,
          textColor: Colors.grey,
        ),
      ],
    );
  }

  Widget _buildBudgetAllocationChart(
    List<EnvelopeModel> envelopes,
    double savings,
  ) {
    final needsBudget = envelopes
        .where(
          (e) =>
              e.type == 'bill' ||
              e.classification.trim().toLowerCase() == 'needs',
        )
        .fold(0.0, (s, e) => s + e.budgetAmount);
    final wantsBudget = envelopes
        .where((e) => e.classification.trim().toLowerCase() == 'wants')
        .fold(0.0, (s, e) => s + e.budgetAmount);
    final totalAllocated = needsBudget + wantsBudget + savings;

    final sections = <PieChartSectionData>[];
    void addSection(Color color, double value) {
      if (value <= 0) return;
      sections.add(
        PieChartSectionData(
          color: color,
          value: value,
          title: "${((value / totalAllocated) * 100).toStringAsFixed(0)}%",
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
        _legendRow(Colors.blue, "Needs", needsBudget, totalAllocated),
        _legendRow(Colors.orange, "Wants", wantsBudget, totalAllocated),
        _legendRow(Colors.green, "Savings", savings, totalAllocated),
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
