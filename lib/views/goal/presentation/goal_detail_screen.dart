import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/goal_model.dart';
import 'package:spendsmart/services/goal_service.dart';
import 'package:spendsmart/views/goal/widgets/goal_modals.dart';

class GoalDetailScreen extends ConsumerWidget {
  final GoalModel goal;

  const GoalDetailScreen({super.key, required this.goal});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalService = ref.watch(goalServiceProvider);
    final goalColor = Color(goal.colorValue);
    final progress = goal.targetAmount > 0
        ? goal.currentAmount / goal.targetAmount
        : 0.0;
    final percentage = (progress * 100).toInt();
    final isComplete = percentage >= 100;

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: WidgetText(
          text: goal.title,
          fontWeight: FontWeight.bold,
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'edit') {
                showEditGoalModal(context, ref, goal);
              } else if (value == 'delete') {
                _confirmDeleteGoal(context, ref);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Ionicons.create_outline, size: 18),
                    SizedBox(width: 8),
                    Text('Edit Goal'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Ionicons.trash_outline, color: Colors.red, size: 18),
                    SizedBox(width: 8),
                    Text('Delete', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: !isComplete
          ? FloatingActionButton.extended(
              onPressed: () => showContributeToGoalModal(context, ref, goal),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Ionicons.add, size: 18),
              label: const Text('Add Savings'),
            )
          : null,
      body: goalService == null
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(20.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Progress card
                        _buildProgressCard(context, goalColor, percentage),
                        SizedBox(height: 24.h),
                        const WidgetText(
                          text: "Contribution History",
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        SizedBox(height: 8.h),
                      ],
                    ),
                  ),
                ),
                // Contribution list
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 100.h),
                  sliver: _buildContributionList(goalService, goalColor, ref),
                ),
              ],
            ),
    );
  }

  Widget _buildProgressCard(
      BuildContext context, Color goalColor, int percentage) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.black,
        borderRadius: BorderRadius.circular(24.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(10.w),
                decoration: BoxDecoration(
                  color: goalColor.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  IconData(goal.iconCode, fontFamily: 'MaterialIcons'),
                  color: goalColor,
                  size: 22.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WidgetText(
                      text: goal.title,
                      textColor: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16.sp,
                    ),
                    if (goal.hasDeadline)
                      WidgetText(
                        text: 'Target: ${goal.deadline}',
                        textColor: Colors.white70,
                        fontSize: 12.sp,
                      ),
                  ],
                ),
              ),
              WidgetText(
                text: '$percentage%',
                textColor: goalColor,
                fontWeight: FontWeight.bold,
                fontSize: 18.sp,
              ),
            ],
          ),
          SizedBox(height: 20.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(6.r),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              valueColor: AlwaysStoppedAnimation<Color>(goalColor),
              minHeight: 8.h,
            ),
          ),
          SizedBox(height: 12.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              WidgetText(
                text: formatPeso(goal.currentAmount),
                textColor: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14.sp,
              ),
              WidgetText(
                text: formatPeso(goal.targetAmount),
                textColor: Colors.white70,
                fontSize: 14.sp,
              ),
            ],
          ),
          SizedBox(height: 4.h),
          WidgetText(
            text:
                '${formatPeso(goal.targetAmount - goal.currentAmount)} remaining',
            textColor: Colors.white54,
            fontSize: 12.sp,
          ),
        ],
      ),
    );
  }

  Widget _buildContributionList(GoalService goalService, Color goalColor, WidgetRef ref) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: goalService.getContributions(goal.id),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SliverToBoxAdapter(
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final contributions = snapshot.data ?? [];

        if (contributions.isEmpty) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 40.h),
              child: Center(
                child: Column(
                  children: [
                    Icon(Ionicons.wallet_outline,
                        size: 48.sp, color: Colors.grey.shade400),
                    SizedBox(height: 8.h),
                    WidgetText(
                      text: 'No contributions yet',
                      fontSize: 13.sp,
                      textColor: Colors.grey,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final contribution = contributions[index];
              final amount =
                  (contribution['amount'] as num?)?.toDouble() ?? 0.0;
              final walletName =
                  contribution['walletName'] as String? ?? 'Unknown';
              final walletId = contribution['walletId'] as String?;
              final contributionId = contribution['id'] as String? ?? '';
              final date =
                  (contribution['date'] as Timestamp?)?.toDate();
              final dateStr = date != null
                  ? DateFormat('MMM d, yyyy • h:mm a').format(date)
                  : '';

              return Padding(
                padding: EdgeInsets.only(bottom: 8.h),
                child: ListTile(
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 4.h,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  tileColor: Theme.of(context).cardColor,
                  leading: CircleAvatar(
                    backgroundColor: goalColor.withValues(alpha: 0.1),
                    child: Icon(
                      Ionicons.arrow_up,
                      color: goalColor,
                      size: 20,
                    ),
                  ),
                  title: WidgetText(
                    text: '+ ${formatPeso(amount)}',
                    fontWeight: FontWeight.w600,
                    textColor: Colors.green,
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      WidgetText(
                        text: 'From: $walletName',
                        fontSize: 12.sp,
                        textColor: Colors.grey,
                      ),
                      if (dateStr.isNotEmpty)
                        WidgetText(
                          text: dateStr,
                          fontSize: 11.sp,
                          textColor: Colors.grey.shade500,
                        ),
                    ],
                  ),
                  onTap: () => _showContributionOptions(
                    context,
                    ref,
                    contributionId: contributionId,
                    amount: amount,
                    walletId: walletId,
                    walletName: walletName,
                    dateStr: dateStr,
                  ),
                ),
              );
            },
            childCount: contributions.length,
          ),
        );
      },
    );
  }

  double get progress =>
      goal.targetAmount > 0 ? goal.currentAmount / goal.targetAmount : 0.0;

  void _confirmDeleteGoal(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Goal'),
        content: Text(
          'Delete "${goal.title}"? This will remove the goal and refund all contributions back to their wallets. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final goalService = ref.read(goalServiceProvider);
    if (goalService == null) return;

    try {
      await goalService.deleteGoal(goal.id);
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Goal deleted and contributions refunded')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete: $e')),
        );
      }
    }
  }

  void _showContributionOptions(
    BuildContext context,
    WidgetRef ref, {
    required String contributionId,
    required double amount,
    required String? walletId,
    required String walletName,
    required String dateStr,
  }) {
    final parentContext = context;
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.all(20.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WidgetText(
                text: 'Contribution Details',
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 16.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const WidgetText(text: 'Amount', textColor: Colors.grey),
                  WidgetText(
                    text: formatPeso(amount),
                    fontWeight: FontWeight.w600,
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const WidgetText(text: 'From', textColor: Colors.grey),
                  WidgetText(text: walletName, fontWeight: FontWeight.w500),
                ],
              ),
              if (dateStr.isNotEmpty) ...[
                SizedBox(height: 8.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const WidgetText(text: 'Date', textColor: Colors.grey),
                    WidgetText(text: dateStr, fontSize: 12.sp),
                  ],
                ),
              ],
              SizedBox(height: 24.h),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _confirmRemoveContribution(
                      parentContext,
                      ref,
                      contributionId: contributionId,
                      amount: amount,
                      walletId: walletId,
                      walletName: walletName,
                    );
                  },
                  icon: const Icon(Ionicons.trash_outline, size: 18),
                  label: const Text('Remove Contribution'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(vertical: 14.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                ),
              ),
              SizedBox(height: 8.h),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmRemoveContribution(
    BuildContext context,
    WidgetRef ref, {
    required String contributionId,
    required double amount,
    required String? walletId,
    required String walletName,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Contribution'),
        content: Text(
          'Remove ${formatPeso(amount)} from this goal? The balance will be refunded to $walletName.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final goalService = ref.read(goalServiceProvider);
    if (goalService == null) return;

    try {
      await goalService.removeContribution(
        goalId: goal.id,
        contributionId: contributionId,
        amount: amount,
        walletId: walletId,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Contribution removed and balance refunded')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to remove: $e')),
        );
      }
    }
  }
}
