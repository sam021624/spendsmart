import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/services/activity_log_service.dart';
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
import '../../../services/envelope_service.dart';

void showAdjustBudgetModal(
  BuildContext context,
  WidgetRef ref,
  EnvelopeModel envelope,
) {
  final TextEditingController adjustController = TextEditingController();
  bool isAdding = true;
  String selectedCategory = envelope.category;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) {
      final unallocated = ref.watch(unallocatedBalanceProvider);

      return StatefulBuilder(
        builder: (context, setModalState) {
          String? adjustError;
          final amount = CurrencyInputFormatter.parse(adjustController.text);

          if (isAdding && amount > unallocated) {
            adjustError = "Not enough unallocated funds!";
          } else if (!isAdding && amount > envelope.remainingAmount) {
            adjustError =
                "Cannot deduct more than remaining ${formatPeso(envelope.remainingAmount)}";
          }

          return Padding(
            padding: EdgeInsets.only(
              left: 20.w,
              right: 20.w,
              top: 20.h,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 12.h,
              children: [
                WidgetText(
                  text: "Adjust ${envelope.name}",
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                ),

                // Add/Deduct toggle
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
                          text: "Add Funds",
                          textColor: isAdding
                              ? AppColors.white
                              : AppColors.primary,
                          color: isAdding
                              ? AppColors.primary
                              : Colors.transparent,
                          onPressed: () => setModalState(() => isAdding = true),
                        ),
                      ),
                      Expanded(
                        child: WidgetButton(
                          text: "Deduct",
                          textColor: !isAdding
                              ? AppColors.white
                              : AppColors.red,
                          color: !isAdding ? AppColors.red : Colors.transparent,
                          onPressed: () =>
                              setModalState(() => isAdding = false),
                        ),
                      ),
                    ],
                  ),
                ),

                WidgetText(
                  text: isAdding
                      ? "Available to add: ${formatPeso(unallocated)}"
                      : "Remaining in Envelope: ${formatPeso(envelope.remainingAmount)}",
                  fontSize: 12.sp,
                  textColor: Colors.grey,
                ),

                WidgetTextField(
                  controller: adjustController,
                  hintText: 'Enter amount',
                  prefixText: "₱ ",
                  inputFormatters: [CurrencyInputFormatter()],
                  keyboardType: TextInputType.number,
                  iconData: Ionicons.cash_outline,
                  onChanged: (val) => setModalState(() {}),
                  maxValue: 999999999,
                ),

                if (adjustError != null)
                  WidgetText(
                    text: adjustError,
                    textColor: Colors.red,
                    fontSize: 10.sp,
                  ),

                // Category selector
                const WidgetText(text: "Category", fontWeight: FontWeight.bold),
                Row(
                  children: ["Needs", "Wants"].map((cat) {
                    final isSelected =
                        selectedCategory == cat ||
                        (selectedCategory == 'Need' && cat == 'Needs') ||
                        (selectedCategory == 'Want' && cat == 'Wants');
                    return Expanded(
                      child: GestureDetector(
                        onTap: () =>
                            setModalState(() => selectedCategory = cat),
                        child: Container(
                          margin: EdgeInsets.symmetric(horizontal: 4.w),
                          padding: EdgeInsets.symmetric(vertical: 10.h),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primary
                                : Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          alignment: Alignment.center,
                          child: WidgetText(
                            text: cat,
                            textColor: isSelected ? Colors.white : null,
                            fontSize: 12.sp,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                WidgetButton(
                  text: "Confirm",
                  onPressed:
                      (adjustError != null || adjustController.text.isEmpty)
                      ? null
                      : () async {
                          final amt = CurrencyInputFormatter.parse(
                            adjustController.text,
                          );
                          final service = ref.read(envelopeServiceProvider);
                          if (service == null) return;

                          final newBudget = isAdding
                              ? envelope.budgetAmount + amt
                              : envelope.budgetAmount - amt;
                          final newRemaining = isAdding
                              ? envelope.remainingAmount + amt
                              : envelope.remainingAmount - amt;

                          await service.updateEnvelopeBudget(
                            id: envelope.id,
                            newBudget: newBudget,
                            newRemaining: newRemaining,
                          );

                          // Update category if changed
                          if (selectedCategory != envelope.category &&
                              selectedCategory != 'Need' &&
                              selectedCategory != 'Want') {
                            final uid = FirebaseAuth.instance.currentUser?.uid;
                            if (uid != null) {
                              await FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(uid)
                                  .collection('envelopes')
                                  .doc(envelope.id)
                                  .update({'category': selectedCategory});
                            }
                          }

                          await ActivityLogService.log(
                            type: ActivityType.budgetAdjusted,
                            description:
                                '${isAdding ? "Added" : "Deducted"} ${formatPeso(amt)} ${isAdding ? "to" : "from"} ${envelope.name}',
                            metadata: {
                              'envelopeId': envelope.id,
                              'amount': amt,
                              'isAdding': isAdding,
                            },
                          );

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
