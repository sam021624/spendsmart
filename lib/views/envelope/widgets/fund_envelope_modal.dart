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

/// Shows a modal to fund an existing envelope from the Ready to Assign balance.
void showFundEnvelopeModal(
  BuildContext context,
  WidgetRef ref,
  EnvelopeModel envelope,
) {
  final amountController = TextEditingController();

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          final unallocated = ref.watch(unallocatedBalanceProvider);
          final amount = CurrencyInputFormatter.parse(amountController.text);

          return Padding(
            padding: EdgeInsets.only(
              left: 20.w,
              right: 20.w,
              top: 20.h,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WidgetText(
                    text: "Fund ${envelope.name}",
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

                  // Ready to Assign balance indicator
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                    decoration: BoxDecoration(
                      color: unallocated > 0
                          ? AppColors.primary.withValues(alpha: 0.08)
                          : Colors.red.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(
                        color: unallocated > 0
                            ? AppColors.primary.withValues(alpha: 0.3)
                            : Colors.red.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Ionicons.wallet_outline,
                          size: 18.sp,
                          color: unallocated > 0 ? AppColors.primary : Colors.red,
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              WidgetText(
                                text: 'Ready to Assign',
                                fontSize: 11.sp,
                                textColor: Colors.grey,
                              ),
                              WidgetText(
                                text: formatPeso(unallocated),
                                fontSize: 15.sp,
                                fontWeight: FontWeight.bold,
                                textColor: unallocated > 0 ? AppColors.primary : Colors.red,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 16.h),

                  // Amount field
                  WidgetTextField(
                    controller: amountController,
                    hintText: 'Amount to allocate (e.g. 5000)',
                    prefixText: "₱ ",
                    inputFormatters: [CurrencyInputFormatter()],
                    keyboardType: TextInputType.number,
                    iconData: Ionicons.cash_outline,
                    onChanged: (_) => setModalState(() {}),
                    maxValue: 999999999,
                  ),
                  SizedBox(height: 20.h),

                  // Fund button
                  WidgetButton(
                    text: "Allocate Funds",
                    onPressed: (amount <= 0)
                        ? null
                        : () async {
                            if (amount > unallocated) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content:
                                      Text('Insufficient Ready to Assign balance.'),
                                ),
                              );
                              return;
                            }

                            final service =
                                ref.read(envelopeServiceProvider);
                            if (service == null) return;

                            await service.fundEnvelopeFromReadyToAssign(
                              envelopeId: envelope.id,
                              amount: amount,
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
