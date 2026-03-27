import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/goal_model.dart';
import 'package:spendsmart/services/goal_service.dart';
import 'package:spendsmart/views/goal/widgets/goal_modals.dart';

class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalsAsync = ref.watch(goalsStreamProvider);

    final vaultAsync = ref.watch(vaultBalanceProvider);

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
                _buildGoalSummaryCard(context, ref, vaultBalance),
                const SizedBox(height: 8),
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
  ) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(24.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4.h,
        children: [
          const WidgetText(text: "Savings Vault", textColor: Colors.white70),
          WidgetText(
            text: "₱ ${globalSavings.toStringAsFixed(2)}",
            textColor: Colors.white,
            fontSize: 26.sp,
            fontWeight: FontWeight.bold,
          ),
          TextButton(
            onPressed: () => showAddSavingsModal(context, ref),
            child: const WidgetText(
              text: "+ Add to Vault",
              textColor: AppColors.white,
            ),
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

    return GestureDetector(
      onTap: () => showEditGoalModal(context, ref, goal),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.withOpacity(0.1)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: goalColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    IconData(
                      goal.iconCode,
                      fontFamily: 'Ionicons',
                      fontPackage: 'ionicons',
                    ),
                    color: goalColor,
                  ),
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
              backgroundColor: Colors.grey.withOpacity(0.1),
              valueColor: AlwaysStoppedAnimation<Color>(goalColor),
              minHeight: 10,
              borderRadius: BorderRadius.circular(5),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "₱${goal.currentAmount.toInt()}",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  "₱${goal.targetAmount.toInt()}",
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
            const SizedBox(height: 16),
            WidgetButton(
              onPressed: () => showAllocationModal(context, ref, goal),
              text: "Allocate from Vault",
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreateGoalButton(BuildContext context, WidgetRef ref) {
    return OutlinedButton.icon(
      onPressed: () => showCreateGoalModal(context, ref),
      icon: const Icon(Icons.add),
      label: const Text("Create a New Goal"),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
