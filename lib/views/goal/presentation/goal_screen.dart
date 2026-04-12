import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/goal_model.dart';
import 'package:spendsmart/providers/balance_provider.dart';
import 'package:spendsmart/services/goal_service.dart';
import 'package:spendsmart/views/goal/widgets/goal_modals.dart';

class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalsAsync = ref.watch(goalsStreamProvider);

    final vaultAsync = ref.watch(vaultBalanceProvider);
    final unallocatedBalance = ref.watch(unallocatedBalanceProvider);

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(
          text: "Savings Goals",
          fontWeight: FontWeight.bold,
        ),
      ),
      body: vaultAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text("Error: $err")),
        data: (vaultBalance) => goalsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text("Error: $err")),
          data: (goals) {
            return ListView(
              padding: const EdgeInsets.all(16.0),
              children: [
                _buildGoalSummaryCard(
                  context,
                  ref,
                  vaultBalance,
                  unallocatedBalance,
                ),
                const SizedBox(height: 16),
                ...goals.map((goal) => _buildGoalCard(context, ref, goal)),
                const SizedBox(height: 8),
                _buildCreateGoalButton(context, ref),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildGoalSummaryCard(
    BuildContext context,
    WidgetRef ref,
    double globalSavings,
    double unallocated,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.black,
        borderRadius: BorderRadius.circular(24.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4.h,
        children: [
          const WidgetText(text: "Savings Vault", textColor: Colors.white70),
          WidgetText(
            text: "${formatPeso(globalSavings)}",
            textColor: Colors.white,
            fontSize: 26.sp,
            fontWeight: FontWeight.bold,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const WidgetText(
                    text: "Available to Save",
                    textColor: Colors.white60,
                    fontSize: 10,
                  ),
                  WidgetText(
                    text: "${formatPeso(unallocated)}",
                    textColor: unallocated > 0
                        ? Colors.greenAccent
                        : Colors.white70,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ],
              ),
              ElevatedButton(
                onPressed: () => showAddSavingsModal(context, ref),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text("+ Deposit"),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGoalCard(BuildContext context, WidgetRef ref, GoalModel goal) {
    double progress = goal.targetAmount > 0
        ? goal.currentAmount / goal.targetAmount
        : 0;
    int percentage = (progress * 100).toInt();
    Color goalColor = Color(goal.colorValue);

    final bool isComplete = percentage >= 100;

    return GestureDetector(
      onTap: () => showEditGoalModal(context, ref, goal),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.withValues(alpha: 0.1)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: goalColor.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Ionicons.star, color: goalColor),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      WidgetText(
                        text: goal.title,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                      WidgetText(
                        text: "Target: ${goal.deadline}",
                        textColor: Colors.grey,
                        fontSize: 12,
                      ),
                    ],
                  ),
                ),
                WidgetText(
                  text: "$percentage%",
                  textColor: goalColor,
                  fontWeight: FontWeight.bold,
                ),
              ],
            ),
            const SizedBox(height: 20),
            LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.grey.withValues(alpha: 0.1),
              valueColor: AlwaysStoppedAnimation<Color>(goalColor),
              minHeight: 10,
              borderRadius: BorderRadius.circular(5),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "${formatPeso(goal.currentAmount)}",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Text(
                  "${formatPeso(goal.targetAmount)}",
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (!isComplete)
              WidgetButton(
                onPressed: () => showAllocationModal(context, ref, goal),
                text: "Allocate from Vault",
              )
            else
              Container(
                padding: EdgeInsets.symmetric(vertical: 10.h),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                alignment: Alignment.center,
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
                      text: "Goal Reached!",
                      textColor: Colors.green,
                      fontWeight: FontWeight.bold,
                      fontSize: 13.sp,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreateGoalButton(BuildContext context, WidgetRef ref) {
    return OutlinedButton.icon(
      onPressed: () => showCreateGoalModal(context, ref),
      icon: const Icon(Icons.add, color: AppColors.primary),
      label: const WidgetText(
        text: "Create a New Goal",
        textColor: AppColors.primary,
      ),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
