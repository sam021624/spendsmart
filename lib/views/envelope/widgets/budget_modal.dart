import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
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
  final budgetController = TextEditingController(
    text: envelope.budgetAmount.toStringAsFixed(0),
  );
  final nameController = TextEditingController(text: envelope.name);
  String selectedType = envelope.type;
  String selectedClassification = envelope.classification;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          final newAmount = CurrencyInputFormatter.parse(budgetController.text);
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
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WidgetText(
                    text: "Edit Envelope",
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  SizedBox(height: 16.h),

                  // Envelope name
                  const WidgetText(text: "Name", fontWeight: FontWeight.w500),
                  SizedBox(height: 8.h),
                  WidgetTextField(
                    controller: nameController,
                    hintText: 'Envelope name',
                    iconData: Ionicons.pricetag_outline,
                    onChanged: (_) => setModalState(() {}),
                  ),
                  SizedBox(height: 16.h),

                  // Envelope type selection
                  const WidgetText(text: "Type", fontWeight: FontWeight.w500),
                  SizedBox(height: 8.h),
                  Row(
                    children: [
                      _buildTypeChip(
                        context: context,
                        label: 'Spending',
                        value: 'spending',
                        selectedValue: selectedType,
                        icon: Ionicons.cart_outline,
                        onTap: () =>
                            setModalState(() => selectedType = 'spending'),
                      ),
                      SizedBox(width: 8.w),
                      _buildTypeChip(
                        context: context,
                        label: 'Bill',
                        value: 'bill',
                        selectedValue: selectedType,
                        icon: Ionicons.receipt_outline,
                        onTap: () => setModalState(() => selectedType = 'bill'),
                      ),
                    ],
                  ),
                  SizedBox(height: 16.h),

                  // Classification: Needs or Wants
                  const WidgetText(
                    text: "Classification",
                    fontWeight: FontWeight.w500,
                  ),
                  SizedBox(height: 8.h),
                  Row(
                    children: [
                      _buildTypeChip(
                        context: context,
                        label: 'Needs',
                        value: 'needs',
                        selectedValue: selectedClassification,
                        icon: Ionicons.shield_checkmark_outline,
                        onTap: () => setModalState(
                          () => selectedClassification = 'needs',
                        ),
                      ),
                      SizedBox(width: 8.w),
                      _buildTypeChip(
                        context: context,
                        label: 'Wants',
                        value: 'wants',
                        selectedValue: selectedClassification,
                        icon: Ionicons.heart_outline,
                        onTap: () => setModalState(
                          () => selectedClassification = 'wants',
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 16.h),

                  // Budget amount
                  const WidgetText(text: "Budget", fontWeight: FontWeight.w500),
                  SizedBox(height: 4.h),
                  WidgetText(
                    text: "Current: ${formatPeso(envelope.budgetAmount)}",
                    fontSize: 12.sp,
                    textColor: Colors.grey,
                  ),
                  SizedBox(height: 8.h),

                  // Ready to Assign indicator
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: 12.w,
                      vertical: 8.h,
                    ),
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
                          color: unallocated > 0
                              ? AppColors.primary
                              : Colors.red,
                        ),
                        SizedBox(width: 8.w),
                        WidgetText(
                          text: 'Ready to Assign: ${formatPeso(unallocated)}',
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w500,
                          textColor: unallocated > 0
                              ? AppColors.primary
                              : Colors.red,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 12.h),

                  WidgetTextField(
                    controller: budgetController,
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
                    text: "Save Changes",
                    onPressed:
                        (newAmount <= 0 || nameController.text.trim().isEmpty)
                        ? null
                        : () async {
                            if (budgetIncrease > 0 &&
                                budgetIncrease > unallocated) {
                              WidgetSnackbar.showError(
                                context: context,
                                message:
                                    'Insufficient Ready to Assign balance.',
                              );
                              return;
                            }

                            final service = ref.read(envelopeServiceProvider);
                            if (service == null) return;

                            try {
                              final newName = nameController.text.trim();
                              if (newName != envelope.name ||
                                  selectedType != envelope.type ||
                                  selectedClassification !=
                                      envelope.classification) {
                                await service.updateEnvelopeDetails(
                                  id: envelope.id,
                                  name: newName,
                                  type: selectedType,
                                  classification: selectedClassification,
                                );
                              }

                              if (newAmount != envelope.budgetAmount) {
                                final spent =
                                    envelope.budgetAmount -
                                    envelope.remainingAmount;
                                final newRemaining = newAmount - spent;

                                await service.updateEnvelopeBudget(
                                  id: envelope.id,
                                  newBudget: newAmount,
                                  newRemaining: newRemaining,
                                );
                              }

                              ref.invalidate(
                                envelopeStreamProvider(envelope.id),
                              );
                              await ref.read(
                                envelopeStreamProvider(envelope.id).future,
                              );

                              if (context.mounted) Navigator.pop(context);
                            } catch (error) {
                              if (!context.mounted) return;
                              WidgetSnackbar.showError(
                                context: context,
                                message: error
                                    .toString()
                                    .replaceFirst('Exception: ', '')
                                    .replaceFirst('ArgumentError: ', ''),
                              );
                            }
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

Widget _buildTypeChip({
  required BuildContext context,
  required String label,
  required String value,
  required String selectedValue,
  required IconData icon,
  required VoidCallback onTap,
}) {
  final isSelected = value == selectedValue;
  return Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 12.h),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12.r),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16.sp,
              color: isSelected ? Colors.white : Colors.grey,
            ),
            SizedBox(width: 6.w),
            WidgetText(
              text: label,
              textColor: isSelected ? Colors.white : null,
              fontSize: 13.sp,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ],
        ),
      ),
    ),
  );
}
