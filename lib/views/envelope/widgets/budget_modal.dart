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
import 'package:spendsmart/providers/envelop_provider.dart';

// 0 = Add, 1 = Deduct, 2 = Transfer
const _kAdd = 0;
const _kDeduct = 1;
const _kTransfer = 2;

void showAdjustBudgetModal(
  BuildContext context,
  WidgetRef ref,
  EnvelopeModel envelope,
) {
  final controller = TextEditingController();
  String selectedCategory = envelope.category;
  int mode = _kAdd;
  EnvelopeModel? transferTarget;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) {
      final unallocated = ref.watch(unallocatedBalanceProvider);
      final allEnvelopes = ref.watch(envelopesStreamProvider).value ?? [];
      final otherEnvelopes = allEnvelopes
          .where((e) => e.id != envelope.id && e.type == 'spending')
          .toList();

      return StatefulBuilder(
        builder: (context, set) {
          final amount = CurrencyInputFormatter.parse(controller.text);

          String? error;
          if (mode == _kAdd && amount > unallocated) {
            error = "Not enough unallocated funds!";
          } else if (mode == _kDeduct && amount > envelope.remainingAmount) {
            error =
                "Cannot deduct more than remaining ${formatPeso(envelope.remainingAmount)}";
          } else if (mode == _kTransfer && amount > envelope.remainingAmount) {
            error =
                "Cannot transfer more than remaining ${formatPeso(envelope.remainingAmount)}";
          }

          final bool canConfirm =
              error == null &&
              controller.text.isNotEmpty &&
              amount > 0 &&
              (mode != _kTransfer || transferTarget != null);

          String hintLabel = mode == _kAdd
              ? "Available: ${formatPeso(unallocated)}"
              : "Remaining: ${formatPeso(envelope.remainingAmount)}";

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

                // Single 3-option toggle
                Container(
                  padding: EdgeInsets.all(4.w),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(16.r),
                  ),
                  child: Row(
                    children: [
                      _tab(
                        context,
                        set,
                        "Add",
                        _kAdd,
                        mode,
                        AppColors.primary,
                        () => set(() {
                          mode = _kAdd;
                          controller.clear();
                        }),
                      ),
                      _tab(
                        context,
                        set,
                        "Deduct",
                        _kDeduct,
                        mode,
                        AppColors.red,
                        () => set(() {
                          mode = _kDeduct;
                          controller.clear();
                        }),
                      ),
                      _tab(
                        context,
                        set,
                        "Transfer",
                        _kTransfer,
                        mode,
                        Colors.orange,
                        () => set(() {
                          mode = _kTransfer;
                          controller.clear();
                          transferTarget = null;
                        }),
                      ),
                    ],
                  ),
                ),

                WidgetText(
                  text: hintLabel,
                  fontSize: 12.sp,
                  textColor: Colors.grey,
                ),

                WidgetTextField(
                  controller: controller,
                  hintText: 'Enter amount',
                  prefixText: "₱ ",
                  inputFormatters: [CurrencyInputFormatter()],
                  keyboardType: TextInputType.number,
                  iconData: mode == _kTransfer
                      ? Ionicons.swap_horizontal_outline
                      : Ionicons.cash_outline,
                  onChanged: (_) => set(() {}),
                ),

                if (error != null)
                  WidgetText(
                    text: error,
                    textColor: Colors.red,
                    fontSize: 10.sp,
                  ),

                // Transfer destination
                if (mode == _kTransfer) ...[
                  if (otherEnvelopes.isEmpty)
                    WidgetText(
                      text: "No other envelopes available.",
                      textColor: Colors.grey,
                      fontSize: 12.sp,
                    )
                  else
                    DropdownButtonFormField<EnvelopeModel>(
                      isExpanded: true,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(
                          Ionicons.wallet_outline,
                          color: AppColors.primary,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        hintText: "Transfer to...",
                      ),
                      value: transferTarget,
                      items: otherEnvelopes
                          .map(
                            (e) => DropdownMenuItem(
                              value: e,
                              child: WidgetText(text: e.name, fontSize: 13.sp),
                            ),
                          )
                          .toList(),
                      onChanged: (val) => set(() => transferTarget = val),
                    ),
                ],

                // Category (only for Add/Deduct)
                if (mode != _kTransfer) ...[
                  const WidgetText(
                    text: "Category",
                    fontWeight: FontWeight.bold,
                  ),
                  Row(
                    children: ["Needs", "Wants"].map((cat) {
                      final isSelected =
                          selectedCategory == cat ||
                          (selectedCategory == 'Need' && cat == 'Needs') ||
                          (selectedCategory == 'Want' && cat == 'Wants');
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => set(() => selectedCategory = cat),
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
                ],

                WidgetButton(
                  text: mode == _kAdd
                      ? "Add Funds"
                      : mode == _kDeduct
                      ? "Deduct"
                      : "Transfer",
                  color: mode == _kDeduct
                      ? AppColors.red
                      : mode == _kTransfer
                      ? Colors.orange
                      : AppColors.primary,
                  onPressed: canConfirm
                      ? () async {
                          final service = ref.read(envelopeServiceProvider);
                          if (service == null) return;

                          if (mode == _kTransfer) {
                            await service.transferBetweenEnvelopes(
                              from: envelope,
                              to: transferTarget!,
                              amount: amount,
                            );
                          } else {
                            final newBudget = mode == _kAdd
                                ? envelope.budgetAmount + amount
                                : envelope.budgetAmount - amount;
                            final newRemaining = mode == _kAdd
                                ? envelope.remainingAmount + amount
                                : envelope.remainingAmount - amount;

                            await service.updateEnvelopeBudget(
                              id: envelope.id,
                              newBudget: newBudget,
                              newRemaining: newRemaining,
                            );

                            if (selectedCategory != envelope.category &&
                                selectedCategory != 'Need' &&
                                selectedCategory != 'Want') {
                              final uid =
                                  FirebaseAuth.instance.currentUser?.uid;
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
                                  '${mode == _kAdd ? "Added" : "Deducted"} ${formatPeso(amount)} ${mode == _kAdd ? "to" : "from"} ${envelope.name}',
                              metadata: {
                                'envelopeId': envelope.id,
                                'amount': amount,
                                'isAdding': mode == _kAdd,
                              },
                            );
                          }

                          if (context.mounted) Navigator.pop(context);
                        }
                      : null,
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

Widget _tab(
  BuildContext context,
  StateSetter set,
  String label,
  int value,
  int current,
  Color activeColor,
  VoidCallback onTap,
) {
  final isActive = current == value;
  return Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 10.h),
        decoration: BoxDecoration(
          color: isActive ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(12.r),
        ),
        alignment: Alignment.center,
        child: WidgetText(
          text: label,
          fontSize: 12.sp,
          fontWeight: FontWeight.w600,
          textColor: isActive ? Colors.white : activeColor,
        ),
      ),
    ),
  );
}
