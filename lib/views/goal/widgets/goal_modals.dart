import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/common/helper/date_formatter.dart';
import 'package:spendsmart/models/goal_model.dart';
import 'package:spendsmart/providers/balance_provider.dart';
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
              prefixText: "₱ ",
              inputFormatters: [CurrencyInputFormatter()],
              keyboardType: TextInputType.number,
              iconData: Ionicons.cash_outline,
              maxValue: 999999999,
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
                final target = CurrencyInputFormatter.parse(
                  amountController.text,
                );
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
      final unallocated = ref.watch(unallocatedBalanceProvider);
      bool fromVault = false;
      final remaining = goal.targetAmount - goal.currentAmount;

      return StatefulBuilder(
        builder: (context, setInnerState) {
          final balance = fromVault ? vaultBalance : unallocated;
          final inputAmount = CurrencyInputFormatter.parse(controller.text);
          String? err;
          if (controller.text.isNotEmpty && inputAmount > balance) {
            err = fromVault
                ? "Not enough in Vault (Available: ${formatPeso(vaultBalance)})"
                : "Not enough unallocated (Available: ${formatPeso(unallocated)})";
          }
          if (controller.text.isNotEmpty && inputAmount > remaining) {
            err =
                "Exceeds remaining goal amount (${formatPeso(remaining)} left)";
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 24.h,
              left: 24.w,
              right: 24.w,
              top: 20.h,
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

                Container(
                  padding: EdgeInsets.all(4.w),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(16.r),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: WidgetButton(
                          text: "Unallocated",
                          color: !fromVault
                              ? AppColors.primary
                              : Colors.transparent,
                          textColor: !fromVault
                              ? Colors.white
                              : AppColors.primary,
                          onPressed: () => setInnerState(() {
                            fromVault = false;
                            controller.clear();
                          }),
                        ),
                      ),
                      Expanded(
                        child: WidgetButton(
                          text: "Savings Vault",
                          color: fromVault
                              ? AppColors.primary
                              : Colors.transparent,
                          textColor: fromVault
                              ? Colors.white
                              : AppColors.primary,
                          onPressed: () => setInnerState(() {
                            fromVault = true;
                            controller.clear();
                          }),
                        ),
                      ),
                    ],
                  ),
                ),

                WidgetText(
                  text: fromVault
                      ? "Vault Balance: ${formatPeso(vaultBalance)}"
                      : "Unallocated: ${formatPeso(unallocated)}",
                  fontSize: 12.sp,
                  textColor: Colors.grey,
                ),
                WidgetText(
                  text: "Still needed: ${formatPeso(remaining)}",
                  fontSize: 11.sp,
                  textColor: Colors.grey,
                ),

                WidgetTextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  hintText: "Amount to allocate",
                  prefixText: "₱ ",
                  inputFormatters: [CurrencyInputFormatter()],
                  iconData: Ionicons.wallet_outline,
                  onChanged: (_) => setInnerState(() {}),
                ),

                if (err != null)
                  WidgetText(text: err, textColor: Colors.red, fontSize: 12.sp),

                WidgetButton(
                  text: "Confirm Transfer",
                  onPressed: (err != null || inputAmount <= 0)
                      ? null
                      : () async {
                          final service = ref.read(goalServiceProvider);
                          if (service == null) return;
                          if (fromVault) {
                            await service.allocateToGoal(goal, inputAmount);
                          } else {
                            await service.allocateFromUnallocated(
                              goal,
                              inputAmount,
                              unallocated,
                            );
                          }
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
      // 1. Watch the Single Source of Truth provider
      final unallocated = ref.watch(unallocatedBalanceProvider);

      return StatefulBuilder(
        builder: (context, setModalState) {
          final inputAmount = CurrencyInputFormatter.parse(controller.text);
          String? errorMessage;

          // 2. Validation uses the same live provider
          if (controller.text.isNotEmpty && inputAmount > unallocated) {
            errorMessage =
                "Exceeds unallocated income (${formatPesoInt(unallocated)} left)";
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 24.h,
              left: 24.w,
              right: 24.w,
              top: 20.h,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12.h,
              children: [
                const WidgetText(
                  text: "Add to Savings Vault",
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
                WidgetText(
                  text: "Available to save: ${formatPeso(unallocated)}",
                  fontSize: 12.sp,
                  textColor: Colors.grey,
                ),
                WidgetTextField(
                  controller: controller,
                  hintText: "Amount to add",
                  prefixText: "₱ ",
                  inputFormatters: [CurrencyInputFormatter()],
                  keyboardType: TextInputType.number,
                  iconData: Ionicons.wallet_outline,
                  onChanged: (_) => setModalState(() {}),
                  maxValue: 999999999,
                ),
                if (errorMessage != null)
                  WidgetText(
                    text: errorMessage,
                    textColor: Colors.red,
                    fontSize: 12.sp,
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
              ],
            ),
          );
        },
      );
    },
  );
}
