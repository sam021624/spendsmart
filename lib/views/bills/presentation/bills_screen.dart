import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/widgets/month_filter.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/common/helper/date_formatter.dart';
import 'package:spendsmart/models/bill_model.dart';
import 'package:spendsmart/providers/bill_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/views/envelope/widgets/budget_modal.dart';
import 'package:spendsmart/views/envelope/widgets/delete_bill_modal.dart';
import 'package:spendsmart/views/envelope/widgets/delete_modal.dart';
import 'package:spendsmart/views/envelope/widgets/edit_bill_modal.dart';

class BillsScreen extends ConsumerStatefulWidget {
  final String envelopeId;

  const BillsScreen({super.key, required this.envelopeId});

  @override
  ConsumerState<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends ConsumerState<BillsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late DateTime _selectedMonth;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _selectMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedMonth,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      helpText: 'Select Bill Month',
    );
    if (picked != null && mounted) {
      setState(() => _selectedMonth = DateTime(picked.year, picked.month));
    }
  }

  bool _isInSelectedMonth(DateTime date) {
    return date.year == _selectedMonth.year &&
        date.month == _selectedMonth.month;
  }

  void _showCreateBillModal() async {
    final envelopes = ref.read(envelopesStreamProvider).value ?? [];
    final parentEnvelope = envelopes.firstWhere(
      (e) => e.id == widget.envelopeId,
      orElse: () => envelopes.first,
    );

    if (parentEnvelope.budgetAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: WidgetText(
            text:
                "Cannot add bills to an unallocated envelope. Set a budget first!",
            textColor: Colors.white,
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      helpText: "Select Bill Due Date",
    );

    if (pickedDate == null || !mounted) return;

    final nameController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          left: 20.w,
          right: 20.w,
          top: 20.h,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WidgetText(
              text: "Bill Details",
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
            ),
            SizedBox(height: 4.h),
            WidgetText(
              text: "Due on: ${formatDate(pickedDate)}",
              textColor: Colors.blue,
              fontSize: 12.sp,
            ),
            SizedBox(height: 16.h),
            WidgetTextField(
              controller: nameController,
              hintText: 'Bill Name (e.g. Electricity)',
              iconData: Ionicons.receipt_outline,
            ),
            SizedBox(height: 8.h),
            WidgetText(
              text: "You'll enter the amount when paying.",
              fontSize: 11.sp,
              textColor: Colors.grey,
            ),
            SizedBox(height: 24.h),
            WidgetButton(
              text: 'Save Bill',
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isNotEmpty) {
                  final service = ref.read(billServiceProvider);
                  if (service != null) {
                    await service.addBill(
                      name: name,
                      dueDate: pickedDate,
                      envelopeId: widget.envelopeId,
                    );
                    if (context.mounted) Navigator.pop(context);
                  }
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Enter a valid bill name")),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _confirmPayment(BillModel bill) {
    final TextEditingController actualAmountController =
        TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        title: WidgetText(
          text: "Confirm Payment for ${bill.name}",
          fontWeight: FontWeight.bold,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WidgetText(
              text: "Enter the actual amount paid:",
              fontSize: 12.sp,
              textColor: Colors.grey,
            ),
            SizedBox(height: 12.h),
            WidgetTextField(
              controller: actualAmountController,
              hintText: "Amount",
              prefixText: "₱ ",
              inputFormatters: [CurrencyInputFormatter()],
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              iconData: Ionicons.cash_outline,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const WidgetText(text: "Cancel", textColor: AppColors.red),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            child: const WidgetText(
              text: 'Confirm',
              textColor: AppColors.white,
            ),
            onPressed: () async {
              final actualAmount = CurrencyInputFormatter.parse(
                actualAmountController.text,
              );

              if (actualAmount <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Please enter a valid amount")),
                );
                return;
              }

              Navigator.pop(context);

              final service = ref.read(billServiceProvider);
              if (service != null) {
                await service.payBill(bill: bill, actualAmount: actualAmount);
              }
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allEnvelopesAsync = ref.watch(envelopesStreamProvider);
    final billsAsync = ref.watch(billsStreamProvider(widget.envelopeId));

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: allEnvelopesAsync.when(
          data: (envelopes) {
            final envelope = envelopes.firstWhere(
              (e) => e.id == widget.envelopeId,
              orElse: () => envelopes.first,
            );
            return WidgetText(text: envelope.name, fontWeight: FontWeight.bold);
          },
          loading: () =>
              const WidgetText(text: "Bills", fontWeight: FontWeight.bold),
          error: (_, __) =>
              const WidgetText(text: "Bills", fontWeight: FontWeight.bold),
        ),
        actions: [
          allEnvelopesAsync.when(
            data: (envelopes) {
              final envelope = envelopes.firstWhere(
                (e) => e.id == widget.envelopeId,
                orElse: () => envelopes.first,
              );

              return PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') {
                    showAdjustBudgetModal(context, ref, envelope);
                  } else if (value == 'delete') {
                    confirmDeleteEnvelope(
                      context,
                      ref,
                      widget.envelopeId,
                      popAfterDelete: true,
                    );
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Ionicons.create_outline, size: 18),
                        SizedBox(width: 8),
                        Text("Edit Budget"),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Ionicons.trash_outline,
                          color: Colors.red,
                          size: 18,
                        ),
                        SizedBox(width: 8),
                        Text(
                          "Delete Envelope",
                          style: TextStyle(color: Colors.red),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          labelColor: AppColors.primary,
          unselectedLabelColor: Colors.grey,
          labelStyle: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600),
          unselectedLabelStyle: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.normal,
          ),
          tabs: const [
            Tab(text: 'Pending'),
            Tab(text: 'Completed'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        onPressed: _showCreateBillModal,
        label: const WidgetText(text: "Add Bill", textColor: AppColors.white),
        icon: const Icon(Ionicons.add, color: AppColors.white),
      ),
      body: billsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text("Error: $err")),
        data: (bills) {
          final filteredBills = bills
              .where((bill) => _isInSelectedMonth(bill.createdAt))
              .toList();
          final pendingBills = filteredBills
              .where((bill) => !bill.isPaid)
              .toList();
          final completedBills = filteredBills
              .where((bill) => bill.isPaid)
              .toList();

          // Sort pending by due date ascending
          pendingBills.sort((a, b) => a.dueDate.compareTo(b.dueDate));
          // Sort completed by due date descending (most recent first)
          completedBills.sort((a, b) => b.dueDate.compareTo(a.dueDate));

          return Column(
            children: [
              MonthFilter(selectedMonth: _selectedMonth, onTap: _selectMonth),
              // Budget summary card
              _buildBudgetSummaryCard(filteredBills),
              // Tab content
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Pending tab
                    pendingBills.isEmpty
                        ? _buildEmptyState(
                            icon: Ionicons.receipt_outline,
                            title: 'No pending bills',
                            subtitle:
                                'All bills are paid! Tap + to add a new bill.',
                          )
                        : ListView.builder(
                            padding: EdgeInsets.all(16.w),
                            itemCount: pendingBills.length,
                            itemBuilder: (context, index) =>
                                _buildBillCard(pendingBills[index]),
                          ),
                    // Completed tab
                    completedBills.isEmpty
                        ? _buildEmptyState(
                            icon: Ionicons.checkmark_done_circle_outline,
                            title: 'No completed bills yet',
                            subtitle:
                                'Bills will appear here once you mark them as paid.',
                          )
                        : ListView.builder(
                            padding: EdgeInsets.all(16.w),
                            itemCount: completedBills.length,
                            itemBuilder: (context, index) =>
                                _buildBillCard(completedBills[index]),
                          ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBudgetSummaryCard(List<BillModel> bills) {
    final envelopes = ref.watch(envelopesStreamProvider).value ?? [];
    final envelope = envelopes
        .where((e) => e.id == widget.envelopeId)
        .firstOrNull;

    if (envelope == null) return const SizedBox.shrink();

    final totalBudget = envelope.budgetAmount;
    final remaining = envelope.remainingAmount;
    final spent = (totalBudget - remaining).clamp(0.0, double.infinity);
    final progress = totalBudget > 0
        ? (spent / totalBudget).clamp(0.0, 1.0)
        : 0.0;
    final paidCount = bills.where((b) => b.isPaid).length;
    final totalCount = bills.length;

    return Container(
      margin: EdgeInsets.all(16.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primary.withValues(alpha: 0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              WidgetText(
                text: 'Budget',
                fontSize: 13.sp,
                fontWeight: FontWeight.w500,
                textColor: Colors.white.withValues(alpha: 0.9),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: WidgetText(
                  text: '$paidCount / $totalCount paid',
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w600,
                  textColor: Colors.white,
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          WidgetText(
            text: formatPeso(remaining),
            fontSize: 26.sp,
            fontWeight: FontWeight.bold,
            textColor: Colors.white,
          ),
          SizedBox(height: 4.h),
          WidgetText(
            text: 'remaining of ${formatPeso(totalBudget)}',
            fontSize: 11.sp,
            textColor: Colors.white.withValues(alpha: 0.7),
          ),
          SizedBox(height: 12.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(6.r),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6.h,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 64.sp, color: Colors.grey.shade400),
            SizedBox(height: 16.h),
            WidgetText(
              text: title,
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
            ),
            SizedBox(height: 8.h),
            WidgetText(
              text: subtitle,
              fontSize: 13.sp,
              textColor: Colors.grey,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBillCard(BillModel bill) {
    final envelopes = ref.watch(envelopesStreamProvider).value ?? [];
    final parentEnvelope = envelopes.firstWhere(
      (e) => e.id == widget.envelopeId,
      orElse: () => envelopes.first,
    );
    final bool canAfford = parentEnvelope.remainingAmount >= bill.amount;

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      decoration: BoxDecoration(
        color: bill.isPaid
            ? Colors.green.withValues(alpha: 0.05)
            : Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: bill.isPaid
              ? Colors.green.withValues(alpha: 0.15)
              : Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(14.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Status icon
                Container(
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    color: bill.isPaid
                        ? Colors.green.withValues(alpha: 0.1)
                        : Colors.orange.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    bill.isPaid
                        ? Ionicons.checkmark_done
                        : Ionicons.calendar_outline,
                    color: bill.isPaid ? Colors.green : Colors.orange,
                    size: 20.sp,
                  ),
                ),
                SizedBox(width: 12.w),
                // Bill info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      WidgetText(
                        text: bill.name,
                        fontWeight: FontWeight.bold,
                        fontSize: 14.sp,
                        textColor: bill.isPaid ? Colors.grey : null,
                      ),
                      SizedBox(height: 2.h),
                      WidgetText(
                        text: bill.isPaid
                            ? 'Paid: ${formatPeso(bill.paidAmount > 0 ? bill.paidAmount : bill.amount)}'
                            : 'Due: ${formatDate(bill.dueDate)}',
                        fontSize: 12.sp,
                        textColor: bill.isPaid ? Colors.green : Colors.orange,
                      ),
                    ],
                  ),
                ),
                // Actions
                PopupMenuButton<String>(
                  icon: Icon(
                    Ionicons.ellipsis_vertical,
                    size: 18.sp,
                    color: Colors.grey,
                  ),
                  onSelected: (value) {
                    if (value == 'edit') showEditBillModal(context, ref, bill);
                    if (value == 'delete') {
                      confirmDeleteBill(context, ref, bill, widget.envelopeId);
                    }
                  },
                  itemBuilder: (context) => [
                    if (!bill.isPaid)
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Ionicons.create_outline, size: 16),
                            SizedBox(width: 8),
                            Text("Edit"),
                          ],
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Ionicons.trash_outline,
                            size: 16,
                            color: Colors.red,
                          ),
                          SizedBox(width: 8),
                          Text("Delete", style: TextStyle(color: Colors.red)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            // Pay button for unpaid bills
            if (!bill.isPaid) ...[
              SizedBox(height: 12.h),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: canAfford ? () => _confirmPayment(bill) : null,
                  icon: Icon(Ionicons.checkmark_circle_outline, size: 18.sp),
                  label: Text(
                    canAfford ? 'Mark as Paid' : 'Insufficient Budget',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: canAfford
                        ? AppColors.primary
                        : Colors.grey.shade300,
                    foregroundColor: canAfford ? Colors.white : Colors.grey,
                    padding: EdgeInsets.symmetric(vertical: 12.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                ),
              ),
            ],
            // Paid confirmation for completed bills
            if (bill.isPaid) ...[
              SizedBox(height: 10.h),
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(vertical: 8.h),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Ionicons.checkmark_circle,
                      color: Colors.green,
                      size: 16.sp,
                    ),
                    SizedBox(width: 6.w),
                    WidgetText(
                      text: "Paid",
                      textColor: Colors.green,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.sp,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
