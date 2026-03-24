import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/models/envelope_model.dart';

import '../../../services/envelope_service.dart';

void showAdjustBudgetModal(
  BuildContext context,
  WidgetRef ref,
  EnvelopeModel envelope,
  double unallocatedBalance,
) {
  final TextEditingController adjustController = TextEditingController();
  String? adjustError;
  bool isAdding = true; // Toggle between Add and Deduct

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) => StatefulBuilder(
      builder: (context, setModalState) => Padding(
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
              text: "Adjust ${envelope.name} Budget",
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
            ),

            // Toggle Switch for Add/Deduct
            Container(
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: WidgetButton(
                      text: "Add Funds",
                      textColor: isAdding ? AppColors.white : AppColors.primary,
                      color: isAdding ? AppColors.primary : Colors.transparent,
                      onPressed: () => setModalState(() => isAdding = true),
                    ),
                  ),
                  Expanded(
                    child: WidgetButton(
                      text: "Deduct",
                      textColor: isAdding ? AppColors.red : AppColors.white,
                      color: !isAdding ? AppColors.red : Colors.transparent,
                      onPressed: () => setModalState(() => isAdding = false),
                    ),
                  ),
                ],
              ),
            ),

            WidgetText(
              text: isAdding
                  ? "Available to add: ₱${unallocatedBalance.toStringAsFixed(2)}"
                  : "Current Budget: ₱${envelope.budgetAmount.toStringAsFixed(2)}",
              fontSize: 12.sp,
              textColor: Colors.grey,
            ),

            WidgetTextField(
              controller: adjustController,
              hintText: 'Enter amount',
              keyboardType: TextInputType.number,
              iconData: Ionicons.cash_outline,
              onChanged: (val) {
                final amount = double.tryParse(val) ?? 0.0;
                setModalState(() {
                  if (isAdding && amount > unallocatedBalance) {
                    adjustError = "Not enough unallocated funds!";
                  } else if (!isAdding && amount > envelope.remainingAmount) {
                    adjustError =
                        "Cannot deduct more than remaining ₱${envelope.remainingAmount}";
                  } else {
                    adjustError = null;
                  }
                });
              },
            ),

            if (adjustError != null)
              WidgetText(
                text: adjustError!,
                textColor: Colors.red,
                fontSize: 10.sp,
              ),

            WidgetButton(
              text: "Confirm Adjustment",
              onPressed: (adjustError != null || adjustController.text.isEmpty)
                  ? null
                  : () async {
                      final amount =
                          double.tryParse(adjustController.text) ?? 0.0;
                      final service = ref.read(envelopeServiceProvider);

                      // Calculate the new values
                      double newBudget = isAdding
                          ? envelope.budgetAmount + amount
                          : envelope.budgetAmount - amount;

                      double newRemaining = isAdding
                          ? envelope.remainingAmount + amount
                          : envelope.remainingAmount - amount;

                      // Call the service with the correct 3 parameters (id + 2 data fields)
                      await service!.updateEnvelopeBudget(
                        id: envelope.id,
                        newBudget: newBudget,
                        newRemaining: newRemaining,
                      );

                      if (context.mounted) Navigator.pop(context);
                    },
            ),
          ],
        ),
      ),
    ),
  );
}
