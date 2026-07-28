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
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/models/wallet_transaction_model.dart';
import 'package:spendsmart/providers/balance_provider.dart';
import 'package:spendsmart/providers/wallet_provider.dart';
import 'package:spendsmart/services/goal_service.dart';

void showCreateGoalModal(BuildContext context, WidgetRef ref) {
  final titleController = TextEditingController();
  final targetController = TextEditingController();
  final savedController = TextEditingController();
  final dateController = TextEditingController();
  final notesController = TextEditingController();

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
          top: 20.h,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WidgetText(
                text: "New Goal",
                fontSize: 20.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 4.h),
              WidgetText(
                text:
                    "Set the target first. The already saved amount is your starting point.",
                fontSize: 12.sp,
                textColor: Colors.grey,
              ),
              SizedBox(height: 16.h),

              // Goal name
              const WidgetText(text: "GOAL NAME", fontWeight: FontWeight.w500),
              SizedBox(height: 6.h),
              WidgetTextField(
                controller: titleController,
                hintText: "e.g. Japan vacation",
                iconData: Ionicons.trophy_outline,
              ),
              SizedBox(height: 12.h),

              // Target amount + Already saved
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const WidgetText(
                          text: "TARGET AMOUNT",
                          fontWeight: FontWeight.w500,
                        ),
                        SizedBox(height: 6.h),
                        WidgetTextField(
                          controller: targetController,
                          hintText: "0",
                          prefixText: "₱ ",
                          inputFormatters: [CurrencyInputFormatter()],
                          keyboardType: TextInputType.number,
                          maxValue: 999999999,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const WidgetText(
                          text: "ALREADY SAVED",
                          fontWeight: FontWeight.w500,
                        ),
                        SizedBox(height: 6.h),
                        WidgetTextField(
                          controller: savedController,
                          hintText: "0",
                          prefixText: "₱ ",
                          inputFormatters: [CurrencyInputFormatter()],
                          keyboardType: TextInputType.number,
                          maxValue: 999999999,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12.h),

              // Target date (optional)
              const WidgetText(
                text: "TARGET DATE (OPTIONAL)",
                fontWeight: FontWeight.w500,
              ),
              SizedBox(height: 6.h),
              GestureDetector(
                onTap: () async {
                  final pickedDate = await showDatePicker(
                    context: context,
                    initialDate:
                        selectedDate ??
                        DateTime.now().add(const Duration(days: 30)),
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
                    hintText: "No target date",
                    iconData: Ionicons.calendar_outline,
                  ),
                ),
              ),
              if (dateController.text.isNotEmpty)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      setModalState(() {
                        selectedDate = null;
                        dateController.clear();
                      });
                    },
                    child: const Text("Clear date"),
                  ),
                ),
              SizedBox(height: 12.h),

              // Notes
              const WidgetText(text: "NOTES", fontWeight: FontWeight.w500),
              SizedBox(height: 6.h),
              WidgetTextField(
                controller: notesController,
                hintText: "Optional reminder for yourself",
                iconData: Ionicons.document_text_outline,
              ),
              SizedBox(height: 20.h),

              // Create button
              WidgetButton(
                text: "Create goal",
                onPressed: () async {
                  final title = titleController.text.trim();
                  final target = CurrencyInputFormatter.parse(
                    targetController.text,
                  );
                  final alreadySaved = CurrencyInputFormatter.parse(
                    savedController.text,
                  );
                  final dateDisplay = dateController.text;

                  if (title.isNotEmpty && target > 0) {
                    final service = ref.read(goalServiceProvider);
                    if (service != null) {
                      await service.createGoalWithInitial(
                        title: title,
                        target: target,
                        initialAmount: alreadySaved,
                        deadline: dateDisplay.isNotEmpty ? dateDisplay : null,
                        iconCode: Ionicons.star.codePoint,
                        color: Colors.indigo,
                      );
                      if (context.mounted) Navigator.pop(context);
                    }
                  }
                },
              ),
              SizedBox(height: 8.h),
            ],
          ),
        ),
      ),
    ),
  );
}

void showEditGoalModal(BuildContext context, WidgetRef ref, GoalModel goal) {
  final titleController = TextEditingController(text: goal.title);
  final targetController = TextEditingController(
    text: goal.targetAmount.toStringAsFixed(0),
  );
  final dateController = TextEditingController(text: goal.deadline ?? '');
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
          top: 24.h,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WidgetText(
              text: "Edit Goal",
              fontSize: 20.sp,
              fontWeight: FontWeight.bold,
            ),
            SizedBox(height: 16.h),
            WidgetTextField(
              controller: titleController,
              hintText: "Goal Title",
              iconData: Ionicons.pencil_outline,
            ),
            SizedBox(height: 12.h),
            WidgetTextField(
              controller: targetController,
              hintText: "Target Amount",
              prefixText: "₱ ",
              keyboardType: TextInputType.number,
              iconData: Ionicons.cash_outline,
            ),
            SizedBox(height: 12.h),
            const WidgetText(
              text: "TARGET DATE (OPTIONAL)",
              fontWeight: FontWeight.w500,
            ),
            SizedBox(height: 6.h),
            GestureDetector(
              onTap: () async {
                final pickedDate = await showDatePicker(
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
                  hintText: "No target date",
                  iconData: Ionicons.calendar_outline,
                ),
              ),
            ),
            if (dateController.text.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    setModalState(() {
                      selectedDate = null;
                      dateController.clear();
                    });
                  },
                  child: const Text("Clear date"),
                ),
              ),
            SizedBox(height: 20.h),
            WidgetButton(
              text: "Update Goal",
              onPressed: () async {
                final service = ref.read(goalServiceProvider);
                if (service != null) {
                  final dateText = dateController.text.trim();
                  await service.updateGoal(
                    goalId: goal.id,
                    title: titleController.text.trim(),
                    targetAmount:
                        double.tryParse(targetController.text) ??
                        goal.targetAmount,
                    deadline: dateText.isNotEmpty ? dateText : null,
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

/// Shows a modal to contribute savings to a goal from a budget wallet.
void showContributeToGoalModal(
  BuildContext context,
  WidgetRef ref,
  GoalModel goal,
) {
  final amountController = TextEditingController();
  WalletModel? selectedWallet;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) {
      final walletsAsync = ref.watch(walletsStreamProvider);

      return StatefulBuilder(
        builder: (context, setModalState) {
          final amount = CurrencyInputFormatter.parse(amountController.text);
          final remaining = goal.targetAmount - goal.currentAmount;
          final readyToAssign = ref
              .watch(unallocatedBalanceProvider)
              .clamp(0.0, double.infinity)
              .toDouble();
          final budgetWallets = (walletsAsync.value ?? [])
              .where((wallet) => wallet.isDebit && wallet.includeInBudget)
              .toList();
          WalletModel? selectedBudgetWallet;

          for (final wallet in budgetWallets) {
            if (wallet.id == selectedWallet?.id) {
              selectedBudgetWallet = wallet;
              break;
            }
          }

          final availableToSave = selectedBudgetWallet == null
              ? 0.0
              : selectedBudgetWallet.balance < readyToAssign
              ? selectedBudgetWallet.balance
              : readyToAssign;
          String? error;

          if (amountController.text.isNotEmpty) {
            if (amount <= 0) {
              error = 'Enter an amount greater than ₱0';
            } else if (selectedBudgetWallet != null &&
                amount > availableToSave) {
              error =
                  'Exceeds available budget (${formatPeso(availableToSave)} ready to assign)';
            } else if (amount > remaining) {
              error = 'Exceeds remaining (${formatPeso(remaining)} left)';
            }
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 24.h,
              left: 24.w,
              right: 24.w,
              top: 20.h,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WidgetText(
                    text: "Add to ${goal.title}",
                    fontWeight: FontWeight.bold,
                    fontSize: 18.sp,
                  ),
                  SizedBox(height: 4.h),
                  WidgetText(
                    text: "Still needed: ${formatPeso(remaining)}",
                    fontSize: 12.sp,
                    textColor: Colors.grey,
                  ),
                  SizedBox(height: 16.h),

                  WidgetTextField(
                    controller: amountController,
                    keyboardType: TextInputType.number,
                    hintText: "Amount to save",
                    prefixText: "₱ ",
                    inputFormatters: [CurrencyInputFormatter()],
                    iconData: Ionicons.cash_outline,
                    onChanged: (_) => setModalState(() {}),
                    maxValue: 999999999,
                  ),
                  if (error != null) ...[
                    SizedBox(height: 4.h),
                    WidgetText(
                      text: error,
                      textColor: Colors.red,
                      fontSize: 12.sp,
                    ),
                  ],
                  SizedBox(height: 16.h),

                  const WidgetText(
                    text: "From account",
                    fontWeight: FontWeight.w500,
                  ),
                  SizedBox(height: 8.h),
                  walletsAsync.when(
                    data: (_) => budgetWallets.isEmpty
                        ? const WidgetText(
                            text:
                                'No budget accounts are available for savings.',
                            textColor: Colors.grey,
                          )
                        : Wrap(
                            spacing: 8.w,
                            runSpacing: 8.h,
                            children: budgetWallets.map((wallet) {
                              final isSelected =
                                  selectedBudgetWallet?.id == wallet.id;
                              return GestureDetector(
                                onTap: () => setModalState(
                                  () => selectedWallet = wallet,
                                ),
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12.w,
                                    vertical: 8.h,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.primary.withValues(
                                            alpha: 0.15,
                                          )
                                        : Theme.of(
                                            context,
                                          ).colorScheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(12.r),
                                    border: Border.all(
                                      color: isSelected
                                          ? AppColors.primary
                                          : Colors.transparent,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Ionicons.wallet_outline,
                                        size: 18.sp,
                                        color: isSelected
                                            ? AppColors.primary
                                            : Colors.grey,
                                      ),
                                      SizedBox(width: 6.w),
                                      WidgetText(
                                        text: wallet.name,
                                        fontSize: 12.sp,
                                        fontWeight: isSelected
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                        textColor: isSelected
                                            ? AppColors.primary
                                            : null,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, __) =>
                        const WidgetText(text: 'Failed to load wallets'),
                  ),

                  if (selectedBudgetWallet != null) ...[
                    SizedBox(height: 12.h),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: 12.w,
                        vertical: 10.h,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Ionicons.wallet_outline,
                            size: 18.sp,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                WidgetText(
                                  text:
                                      '${selectedBudgetWallet.name} available to save',
                                  fontSize: 11.sp,
                                  textColor: Colors.grey,
                                ),
                                WidgetText(
                                  text: formatPeso(availableToSave),
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.bold,
                                  textColor: AppColors.primary,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  SizedBox(height: 20.h),

                  WidgetButton(
                    text: "Save to goal",
                    onPressed:
                        (error != null ||
                            amount <= 0 ||
                            selectedBudgetWallet == null ||
                            readyToAssign <= 0)
                        ? null
                        : () async {
                            final wallet = selectedBudgetWallet!;
                            final walletService = ref.read(
                              walletServiceProvider,
                            );
                            final goalService = ref.read(goalServiceProvider);
                            if (walletService == null || goalService == null) {
                              return;
                            }

                            await walletService.addTransaction(
                              walletId: wallet.id,
                              type: WalletTransactionType.expense,
                              amount: amount,
                              description: 'Savings: ${goal.title}',
                              date: DateTime.now(),
                              currentBalance: wallet.balance,
                            );

                            await goalService.contributeToGoal(
                              goal,
                              amount,
                              walletId: wallet.id,
                              walletName: wallet.name,
                            );

                            if (context.mounted) Navigator.pop(context);
                          },
                  ),
                  SizedBox(height: 8.h),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
