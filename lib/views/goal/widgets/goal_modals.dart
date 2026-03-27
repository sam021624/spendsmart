import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/core/helper/date_formatter.dart';
import 'package:spendsmart/models/goal_model.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/services/goal_service.dart';

void showCreateGoalModal(BuildContext context, WidgetRef ref) {
  final titleController = TextEditingController();
  final amountController = TextEditingController();
  final dateController = TextEditingController();

  DateTime? selectedDate;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) => StatefulBuilder(
      builder: (context, setModalState) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
          left: 24.w,
          right: 24.w,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8.h,
          children: [
            const WidgetText(
              text: "Set a New Goal",
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),

            WidgetTextField(
              controller: titleController,
              hintText: "Goal Title (e.g. Dream House)",
              iconData: Ionicons.trophy_outline,
            ),

            WidgetTextField(
              controller: amountController,
              hintText: "How much do you need?",
              keyboardType: TextInputType.number,
              iconData: Ionicons.cash_outline,
            ),

            GestureDetector(
              onTap: () async {
                DateTime? pickedDate = await showDatePicker(
                  context: context,
                  initialDate: selectedDate ?? DateTime.now(),
                  firstDate: DateTime.now(),
                  lastDate: DateTime(2035),
                );

                if (pickedDate != null) {
                  setModalState(() {
                    selectedDate = pickedDate;
                    dateController.text = formatDate(pickedDate);
                  });
                }
              },
              child: AbsorbPointer(
                child: WidgetTextField(
                  controller: dateController,
                  hintText: "Target Date",
                  iconData: Ionicons.calendar_outline,
                ),
              ),
            ),

            WidgetButton(
              text: "Create Goal",
              onPressed: () async {
                final title = titleController.text.trim();
                final target = double.tryParse(amountController.text) ?? 0;
                final dateDisplay = dateController.text;

                if (title.isNotEmpty && target > 0 && dateDisplay.isNotEmpty) {
                  await ref
                      .read(goalServiceProvider)
                      ?.createGoal(
                        title: title,
                        target: target,
                        deadline: dateDisplay,
                        iconCode: Ionicons.star.codePoint,
                        color: Colors.indigo,
                      );
                  if (context.mounted) Navigator.pop(context);
                }
              },
            ),
            SizedBox(height: 8.h),
          ],
        ),
      ),
    ),
  );
}

void showEditGoalModal(BuildContext context, WidgetRef ref, GoalModel goal) {
  final titleController = TextEditingController(text: goal.title);
  final targetController = TextEditingController(
    text: goal.targetAmount.toString(),
  );

  final dateController = TextEditingController(text: goal.deadline);
  DateTime selectedDate = DateTime.now();

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) => StatefulBuilder(
      builder: (context, setModalState) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          left: 24.w,
          right: 24.w,
          top: 24.h,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const WidgetText(
              text: "Edit Savings Goal",
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
            const SizedBox(height: 20),

            WidgetTextField(
              controller: titleController,
              hintText: "Goal Title",
              iconData: Ionicons.pencil_outline,
            ),
            const SizedBox(height: 12),
            WidgetTextField(
              controller: targetController,
              hintText: "Target Amount",
              keyboardType: TextInputType.number,
              iconData: Ionicons.cash_outline,
            ),
            const SizedBox(height: 12),

            GestureDetector(
              onTap: () async {
                DateTime? pickedDate = await showDatePicker(
                  context: context,
                  initialDate: selectedDate,
                  firstDate: DateTime.now(),
                  lastDate: DateTime(2035),
                );

                if (pickedDate != null) {
                  setModalState(() {
                    selectedDate = pickedDate;
                    dateController.text = formatDate(pickedDate);
                  });
                }
              },
              child: AbsorbPointer(
                child: WidgetTextField(
                  controller: dateController,
                  hintText: "Target Date",
                  iconData: Ionicons.calendar_outline,
                ),
              ),
            ),
            const SizedBox(height: 24),

            WidgetButton(
              text: "Update Goal",
              onPressed: () async {
                final service = ref.read(goalServiceProvider);
                if (service != null) {
                  await service.updateGoal(
                    goalId: goal.id,
                    title: titleController.text.trim(),
                    targetAmount:
                        double.tryParse(targetController.text) ??
                        goal.targetAmount,
                    deadline: dateController.text,
                    colorValue: goal.colorValue,
                    iconCode: goal.iconCode,
                  );
                  if (context.mounted) Navigator.pop(context);
                }
              },
            ),
            SizedBox(height: 8.h),
          ],
        ),
      ),
    ),
  );
}

void showAllocationModal(BuildContext context, WidgetRef ref, GoalModel goal) {
  final controller = TextEditingController();

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) {
      final vaultBalance = ref.watch(vaultBalanceProvider).value ?? 0.0;

      return StatefulBuilder(
        builder: (context, setModalState) {
          String? errorMessage;
          final inputAmount = double.tryParse(controller.text) ?? 0;

          if (controller.text.isNotEmpty && inputAmount > vaultBalance) {
            errorMessage =
                "Not enough in Vault (Available: ₱${vaultBalance.toInt()})";
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 24.h,
              left: 24.w,
              right: 24.w,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8.h,
              children: [
                WidgetText(
                  text: "Allocate to ${goal.title}",
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
                WidgetTextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  hintText: "Amount to move from Vault",
                  iconData: Ionicons.wallet_outline,
                  onChanged: (value) {
                    setModalState(() {});
                  },
                ),

                if (errorMessage != null)
                  Padding(
                    padding: EdgeInsets.only(top: 8.h),
                    child: WidgetText(
                      text: errorMessage,
                      textColor: Colors.red,
                      fontSize: 12.sp,
                    ),
                  ),

                WidgetButton(
                  text: "Confirm Transfer",
                  onPressed: (errorMessage != null || inputAmount <= 0)
                      ? null
                      : () async {
                          await ref
                              .read(goalServiceProvider)
                              ?.allocateToGoal(goal, inputAmount);
                          if (context.mounted) Navigator.pop(context);
                        },
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

void showAddSavingsModal(BuildContext context, WidgetRef ref) {
  final controller = TextEditingController();

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) {
      final userAsync = ref.watch(userDataProvider);
      final envelopesAsync = ref.watch(envelopesStreamProvider);

      return StatefulBuilder(
        builder: (context, setModalState) {
          final user = userAsync.value;
          final allEnvelopes = envelopesAsync.value ?? [];

          double unallocatedBalance = 0.0;
          if (user != null) {
            final income = user.monthlyIncome;
            final totalAllocated = allEnvelopes.fold(
              0.0,
              (sum, e) => sum + e.budgetAmount,
            );
            unallocatedBalance = income - totalAllocated;
          }

          final inputAmount = double.tryParse(controller.text) ?? 0;
          String? errorMessage;

          if (controller.text.isNotEmpty && inputAmount > unallocatedBalance) {
            errorMessage =
                "Exceeds unallocated income (₱${unallocatedBalance.toStringAsFixed(0)} left)";
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 24.h,
              left: 24.w,
              right: 24.w,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8.h,
              children: [
                const WidgetText(
                  text: "Add to Savings Vault",
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
                WidgetText(
                  text:
                      "Available to save: ₱${unallocatedBalance.toStringAsFixed(2)}",
                  fontSize: 12.sp,
                  textColor: Colors.grey,
                ),
                WidgetTextField(
                  controller: controller,
                  hintText: "Amount to add",
                  keyboardType: TextInputType.number,
                  iconData: Ionicons.wallet_outline,
                  onChanged: (value) => setModalState(() {}),
                ),

                if (errorMessage != null)
                  Padding(
                    padding: EdgeInsets.only(top: 8.h),
                    child: WidgetText(
                      text: errorMessage,
                      textColor: Colors.red,
                      fontSize: 12.sp,
                    ),
                  ),

                WidgetButton(
                  text: "Add to Vault",
                  onPressed: (errorMessage != null || inputAmount <= 0)
                      ? null
                      : () async {
                          await ref
                              .read(goalServiceProvider)
                              ?.updateGlobalSavings(inputAmount);
                          if (context.mounted) Navigator.pop(context);
                        },
                ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      );
    },
  );
}
