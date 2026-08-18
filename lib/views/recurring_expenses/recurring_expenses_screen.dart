import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/date_formatter.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/recurring_expense_model.dart';
import 'package:spendsmart/providers/recurring_expense_provider.dart';
import 'package:spendsmart/views/recurring_expenses/recurring_expense_form_sheet.dart';

class RecurringExpensesScreen extends ConsumerWidget {
  const RecurringExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expensesAsync = ref.watch(recurringExpensesStreamProvider);

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(
          text: "Recurring Expenses",
          fontWeight: FontWeight.bold,
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        onPressed: () => _openAddForm(context),
        icon: const Icon(Ionicons.add, color: AppColors.white),
        label: const WidgetText(
          text: "Add Recurring",
          textColor: AppColors.white,
        ),
      ),
      body: expensesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: WidgetText(text: "Error: $err", textColor: Colors.red),
        ),
        data: (expenses) {
          if (expenses.isEmpty) {
            return _buildEmptyState();
          }
          return ListView.builder(
            padding: EdgeInsets.all(16.w),
            itemCount: expenses.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: EdgeInsets.only(bottom: 12.h),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Ionicons.swap_horizontal_outline,
                        size: 14.sp,
                        color: Colors.grey,
                      ),
                      SizedBox(width: 6.w),
                      WidgetText(
                        text: "Swipe left to delete, right to edit",
                        fontSize: 11.sp,
                        textColor: Colors.grey,
                      ),
                    ],
                  ),
                );
              }
              return _buildExpenseCard(context, ref, expenses[index - 1]);
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Ionicons.repeat_outline,
              size: 64.sp,
              color: Colors.grey.shade400,
            ),
            SizedBox(height: 16.h),
            WidgetText(
              text: "No recurring expenses",
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
            ),
            SizedBox(height: 8.h),
            WidgetText(
              text:
                  "Add recurring expenses to automate your regular bills and subscriptions.",
              fontSize: 13.sp,
              textColor: Colors.grey,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExpenseCard(
    BuildContext context,
    WidgetRef ref,
    RecurringExpenseModel expense,
  ) {
    final isPaused = expense.isPaused;

    return Dismissible(
      key: Key(expense.id),
      background: _buildSwipeBackground(
        alignment: Alignment.centerLeft,
        color: Colors.blue,
        icon: Ionicons.create_outline,
        label: "Edit",
      ),
      secondaryBackground: _buildSwipeBackground(
        alignment: Alignment.centerRight,
        color: AppColors.red,
        icon: Ionicons.trash_outline,
        label: "Delete",
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.endToStart) {
          return _confirmDelete(context, ref, expense);
        } else if (direction == DismissDirection.startToEnd) {
          _openEditForm(context, expense);
          return false;
        }
        return false;
      },
      child: Container(
        margin: EdgeInsets.only(bottom: 12.h),
        decoration: BoxDecoration(
          color: isPaused
              ? Colors.grey.withValues(alpha: 0.08)
              : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: isPaused
                ? Colors.grey.withValues(alpha: 0.2)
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
                  Container(
                    padding: EdgeInsets.all(10.w),
                    decoration: BoxDecoration(
                      color: isPaused
                          ? Colors.grey.withValues(alpha: 0.1)
                          : AppColors.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Ionicons.repeat_outline,
                      color: isPaused ? Colors.grey : AppColors.primary,
                      size: 20.sp,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: WidgetText(
                                text: expense.name,
                                fontWeight: FontWeight.bold,
                                fontSize: 14.sp,
                                textColor: isPaused ? Colors.grey : null,
                              ),
                            ),
                            if (isPaused)
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8.w,
                                  vertical: 3.h,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.orange.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                child: WidgetText(
                                  text: "Paused",
                                  fontSize: 10.sp,
                                  fontWeight: FontWeight.bold,
                                  textColor: Colors.orange,
                                ),
                              ),
                          ],
                        ),
                        SizedBox(height: 2.h),
                        WidgetText(
                          text: formatPeso(expense.amount),
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w600,
                          textColor: isPaused ? Colors.grey : AppColors.primary,
                        ),
                      ],
                    ),
                  ),
                  Transform.scale(
                    scale: 0.7,
                    child: Switch(
                      value: !isPaused,
                      activeThumbColor: AppColors.primary,
                      activeTrackColor: AppColors.primary.withValues(alpha: 0.3),
                      inactiveThumbColor: Colors.grey,
                      inactiveTrackColor: Colors.grey.withValues(alpha: 0.3),
                      onChanged: (_) => _togglePause(ref, expense),
                    ),
                  ),
                ],
              ),
              if (isPaused)
                Padding(
                  padding: EdgeInsets.only(top: 6.h),
                  child: WidgetText(
                    text: "Paused — won't auto-deduct until resumed",
                    fontSize: 10.sp,
                    textColor: Colors.orange,
                  ),
                )
              else
                Padding(
                  padding: EdgeInsets.only(top: 6.h),
                  child: WidgetText(
                    text: "Active — will auto-deduct on schedule",
                    fontSize: 10.sp,
                    textColor: AppColors.primary,
                  ),
                ),
              SizedBox(height: 10.h),
              Divider(
                height: 1,
                color: Colors.grey.withValues(alpha: 0.15),
              ),
              SizedBox(height: 10.h),
              Row(
                children: [
                  _buildInfoChip(
                    icon: Ionicons.calendar_outline,
                    label: _formatFrequency(expense.frequency),
                    isPaused: isPaused,
                  ),
                  SizedBox(width: 12.w),
                  _buildInfoChip(
                    icon: Ionicons.time_outline,
                    label: formatDate(expense.nextExecutionDate),
                    isPaused: isPaused,
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              Row(
                children: [
                  _buildInfoChip(
                    icon: Ionicons.wallet_outline,
                    label: expense.walletName,
                    isPaused: isPaused,
                  ),
                  SizedBox(width: 12.w),
                  _buildInfoChip(
                    icon: Ionicons.pricetag_outline,
                    label: expense.envelopeName,
                    isPaused: isPaused,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoChip({
    required IconData icon,
    required String label,
    required bool isPaused,
  }) {
    return Expanded(
      child: Row(
        children: [
          Icon(
            icon,
            size: 14.sp,
            color: isPaused ? Colors.grey : Colors.grey.shade600,
          ),
          SizedBox(width: 4.w),
          Flexible(
            child: WidgetText(
              text: label,
              fontSize: 11.sp,
              textColor: isPaused ? Colors.grey : Colors.grey.shade600,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSwipeBackground({
    required Alignment alignment,
    required Color color,
    required IconData icon,
    required String label,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16.r),
      ),
      alignment: alignment,
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 20.sp),
          SizedBox(width: 6.w),
          WidgetText(
            text: label,
            textColor: color,
            fontWeight: FontWeight.bold,
            fontSize: 12.sp,
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    RecurringExpenseModel expense,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        title: const WidgetText(
          text: "Delete Recurring Expense",
          fontWeight: FontWeight.bold,
        ),
        content: WidgetText(
          text:
              'Are you sure you want to delete "${expense.name}"? This action cannot be undone.',
          fontSize: 13.sp,
          textColor: Colors.grey,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const WidgetText(text: "Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.red,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const WidgetText(
              text: "Delete",
              textColor: AppColors.white,
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final service = ref.read(recurringExpenseServiceProvider);
      if (service != null) {
        await service.delete(expense.id);
      }
      return true;
    }
    return false;
  }

  void _togglePause(WidgetRef ref, RecurringExpenseModel expense) {
    final service = ref.read(recurringExpenseServiceProvider);
    if (service != null) {
      service.togglePause(expense.id, !expense.isPaused);
    }
  }

  void _openAddForm(BuildContext context) {
    showRecurringExpenseFormSheet(context);
  }

  void _openEditForm(BuildContext context, RecurringExpenseModel expense) {
    showRecurringExpenseFormSheet(context, expense: expense);
  }

  String _formatFrequency(String frequency) {
    switch (frequency) {
      case 'daily':
        return 'Daily';
      case 'weekly':
        return 'Weekly';
      case 'bi-weekly':
        return 'Bi-weekly';
      case 'monthly':
        return 'Monthly';
      default:
        return frequency;
    }
  }
}
