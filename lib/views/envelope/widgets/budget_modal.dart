import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/models/envelope_model.dart';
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
