import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/providers/balance_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';

void showAdjustBudgetModal(
  BuildContext context,
  WidgetRef ref,
  EnvelopeModel envelope,
) {
  final controller = TextEditingController(
    text: envelope.budgetAmount.toStringAsFixed(0),
  );

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          final newAmount = CurrencyInputFormatter.parse(controller.text);
          final unallocated = ref.watch(unallocatedBalanceProvider);
          // How much extra budget is being requested beyond current
          final budgetIncrease = newAmount - envelope.budgetAmount;

          return Padding(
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
                  text: "Edit ${envelope.name} Budget",
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                ),
                SizedBox(height: 4.h),
                WidgetText(
                  text: "Current budget: ${formatPeso(envelope.budgetAmount)}",
                  fontSize: 12.sp,
                  textColor: Colors.grey,
                ),
                SizedBox(height: 8.h),

                // Ready to Assign indicator
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    color: unallocated > 0
                        ? AppColors.primary.withValues(alpha: 0.08)
                        : Colors.red.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Ionicons.wallet_outline,
                        size: 16.sp,
                        color: unallocated > 0 ? AppColors.primary : Colors.red,
                      ),
                      SizedBox(width: 8.w),
                      WidgetText(
                        text: 'Ready to Assign: ${formatPeso(unallocated)}',
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w500,
                        textColor: unallocated > 0 ? AppColors.primary : Colors.red,
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 16.h),

                WidgetTextField(
                  controller: controller,
                  hintText: 'New budget amount',
                  prefixText: "₱ ",
                  inputFormatters: [CurrencyInputFormatter()],
                  keyboardType: TextInputType.number,
                  iconData: Ionicons.cash_outline,
                  onChanged: (_) => setModalState(() {}),
                  maxValue: 999999999,
                ),
                SizedBox(height: 16.h),

                WidgetButton(
                  text: "Update Budget",
                  onPressed: (newAmount <= 0)
                      ? null
                      : () async {
                          // If increasing budget, check against unallocated balance
                          if (budgetIncrease > 0 && budgetIncrease > unallocated) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Insufficient Ready to Assign balance.'),
                              ),
                            );
                            return;
                          }

                          final service = ref.read(envelopeServiceProvider);
                          if (service == null) return;

                          // Calculate how much was spent
                          final spent = envelope.budgetAmount - envelope.remainingAmount;
                          // New remaining = new budget - spent (can be negative if overspent)
                          final newRemaining = newAmount - spent;

                          await service.updateEnvelopeBudget(
                            id: envelope.id,
                            newBudget: newAmount,
                            newRemaining: newRemaining,
                          );

                          if (context.mounted) Navigator.pop(context);
                        },
                ),
                SizedBox(height: 8.h),
              ],
            ),
          );
        },
      );
    },
  );
}
