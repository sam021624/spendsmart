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
import 'package:spendsmart/models/bill_model.dart';
import 'package:spendsmart/providers/bill_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/views/envelope/widgets/budget_modal.dart';
import 'package:spendsmart/views/envelope/widgets/delete_bill_modal.dart';
import 'package:spendsmart/views/envelope/widgets/delete_modal.dart';
import 'package:spendsmart/views/envelope/widgets/edit_bill_modal.dart';

class BillsScreen extends ConsumerWidget {
  final String envelopeId;

  const BillsScreen({super.key, required this.envelopeId});

  void _showCreateBillModal(BuildContext context, WidgetRef ref) async {
    final envelopes = ref.read(envelopesStreamProvider).value ?? [];
    final parentEnvelope = envelopes.firstWhere((e) => e.id == envelopeId);

    if (parentEnvelope.budgetAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: WidgetText(
            text:
                "Cannot add bills to an unallocated envelope. Set a budget first!",
            textColor: Colors.white,
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2030),
      helpText: "Select Bill Due Date",
    );

    if (pickedDate == null) return;

    final nameController = TextEditingController();
    final amountController = TextEditingController();

    if (context.mounted) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
        ),
        builder: (context) => Padding(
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
                text: "Bill Details",
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 4.h),
              WidgetText(
                text: "Due on: ${formatDate(pickedDate)}",
                textColor: Colors.blue,
                fontSize: 12.sp,
              ),
              SizedBox(height: 16.h),
              WidgetTextField(
                controller: nameController,
                hintText: 'Bill Name (e.g. Electricity)',
                iconData: Ionicons.receipt_outline,
              ),
              SizedBox(height: 12.h),
              WidgetTextField(
                controller: amountController,
                hintText: 'Amount Due',
                prefixText: "₱ ",
                inputFormatters: [CurrencyInputFormatter()],
                keyboardType: TextInputType.number,
                iconData: Ionicons.cash_outline,
              ),
              SizedBox(height: 24.h),
              WidgetButton(
                text: 'Save Bill',
                onPressed: () async {
                  final name = nameController.text.trim();
                  final amount = CurrencyInputFormatter.parse(
                    amountController.text,
                  );

                  if (name.isNotEmpty && amount > 0) {
                    final service = ref.read(billServiceProvider);
                    if (service != null) {
                      await service.addBill(
                        name: name,
                        amount: amount,
                        dueDate: pickedDate,
                        envelopeId: envelopeId,
                      );
                      if (context.mounted) Navigator.pop(context);
                    }
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Enter a valid name and amount"),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      );
    }
  }

  void _confirmPayment(BuildContext context, WidgetRef ref, BillModel bill) {
    final TextEditingController actualAmountController = TextEditingController(
      text: bill.amount.toStringAsFixed(0),
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        title: WidgetText(
          text: "Confirm Payment for ${bill.name}",
          fontWeight: FontWeight.bold,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WidgetText(
              text: "Enter the actual amount paid:",
              fontSize: 12.sp,
              textColor: Colors.grey,
            ),
            SizedBox(height: 12.h),
            WidgetTextField(
              controller: actualAmountController,
              hintText: "Amount",
              prefixText: "₱ ",
              inputFormatters: [CurrencyInputFormatter()],
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              iconData: Ionicons.cash_outline,
            ),
            SizedBox(height: 8.h),
            WidgetText(
              text: "Estimated: ${formatPeso(bill.amount)}",
              fontSize: 10.sp,
              textColor: Colors.blueGrey,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const WidgetText(text: "Cancel", textColor: AppColors.red),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            child: WidgetText(text: 'Confirm', textColor: AppColors.white),
            onPressed: () async {
              final actualAmount = CurrencyInputFormatter.parse(
                actualAmountController.text,
              );

              if (actualAmount <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Please enter a valid amount")),
                );
                return;
              }

              Navigator.pop(context);

              final service = ref.read(billServiceProvider);
              if (service != null) {
                await ref
                    .read(billServiceProvider)!
                    .payBill(bill: bill, actualAmount: actualAmount);
              }
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allEnvelopesAsync = ref.watch(envelopesStreamProvider);
    final billsAsync = ref.watch(billsStreamProvider(envelopeId));

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: allEnvelopesAsync.when(
          data: (envelopes) {
            final envelope = envelopes.firstWhere(
              (e) => e.id == envelopeId,
              orElse: () => envelopes.first,
            );
            return WidgetText(
              text: "${envelope.name} (Monthly Bill)",
              fontWeight: FontWeight.bold,
            );
          },
          loading: () => const WidgetText(
            text: "Monthly Bills",
            fontWeight: FontWeight.bold,
          ),
          error: (_, __) => const WidgetText(
            text: "Monthly Bills",
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          allEnvelopesAsync.when(
            data: (envelopes) {
              final envelope = envelopes.firstWhere(
                (e) => e.id == envelopeId,
                orElse: () => envelopes.first,
              );

              return PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') {
                    showAdjustBudgetModal(context, ref, envelope);
                  } else if (value == 'delete') {
                    confirmDeleteEnvelope(context, ref, envelopeId);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Ionicons.create_outline, size: 18),
                        SizedBox(width: 8),
                        Text("Edit Envelope"),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Ionicons.trash_outline,
                          color: Colors.red,
                          size: 18,
                        ),
                        SizedBox(width: 8),
                        Text("Delete", style: TextStyle(color: Colors.red)),
                      ],
                    ),
                  ),
                ],
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
      ),
      body: billsAsync.when(
        data: (bills) {
          if (bills.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Ionicons.receipt_outline,
                    size: 64.sp,
                    color: Colors.grey.shade300,
                  ),
                  SizedBox(height: 16.h),
                  const WidgetText(
                    text: "No bills added yet.",
                    textColor: Colors.grey,
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: EdgeInsets.all(16.w),
            itemCount: bills.length,
            itemBuilder: (context, index) =>
                _buildBillCard(context, ref, bills[index]),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        onPressed: () => _showCreateBillModal(context, ref),
        label: const WidgetText(text: "Add Bill", textColor: AppColors.white),
        icon: const Icon(Ionicons.add, color: AppColors.white),
      ),
    );
  }

  Widget _buildBillCard(BuildContext context, WidgetRef ref, BillModel bill) {
    final envelopes = ref.watch(envelopesStreamProvider).value ?? [];
    final parentEnvelope = envelopes.firstWhere(
      (e) => e.id == envelopeId,
      orElse: () => envelopes.first,
    );
    final bool canAfford = parentEnvelope.remainingAmount >= bill.amount;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: EdgeInsets.only(bottom: 12.h),
      decoration: BoxDecoration(
        color: bill.isPaid
            ? Colors.green.withValues(alpha: 0.05)
            : Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: bill.isPaid
              ? Colors.green.withValues(alpha: 0.15)
              : Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: ListTile(
        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        leading: CircleAvatar(
          backgroundColor: bill.isPaid
              ? Colors.green.withValues(alpha: 0.1)
              : Colors.orange.withValues(alpha: 0.1),
          child: Icon(
            bill.isPaid ? Ionicons.checkmark_done : Ionicons.calendar_outline,
            color: bill.isPaid ? Colors.green : Colors.orange,
            size: 20,
          ),
        ),
        title: WidgetText(
          text: bill.name,
          fontWeight: FontWeight.bold,
          textColor: bill.isPaid ? Colors.grey : null,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 4.h),
            WidgetText(
              text: "${formatPeso(bill.amount)}",
              textColor: bill.isPaid ? Colors.grey : null,
              fontSize: 12.sp,
            ),
            WidgetText(
              text: bill.isPaid
                  ? "Status: Paid"
                  : "Due: ${formatDate(bill.dueDate)}",
              textColor: bill.isPaid ? Colors.green : Colors.orange,
              fontSize: 11.sp,
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!bill.isPaid)
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  elevation: 0,
                  backgroundColor: canAfford
                      ? AppColors.primary.withValues(alpha: 0.1)
                      : Colors.grey.withValues(alpha: 0.1),
                  padding: EdgeInsets.symmetric(horizontal: 12.w),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                ),
                onPressed: canAfford
                    ? () => _confirmPayment(context, ref, bill)
                    : null,
                child: WidgetText(
                  text: "Pay Now",
                  fontSize: 10.sp,
                  textColor: canAfford ? AppColors.primary : Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              )
            else
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: WidgetText(
                  text: "PAID",
                  fontSize: 9.sp,
                  fontWeight: FontWeight.bold,
                  textColor: Colors.green,
                ),
              ),
            PopupMenuButton<String>(
              icon: const Icon(
                Ionicons.ellipsis_vertical,
                size: 18,
                color: Colors.grey,
              ),
              onSelected: (value) {
                if (value == 'edit') showEditBillModal(context, ref, bill);
                if (value == 'delete')
                  confirmDeleteBill(context, ref, bill, envelopeId);
              },
              itemBuilder: (context) => [
                if (!bill.isPaid)
                  const PopupMenuItem(
                    value: 'edit',
                    child: WidgetText(text: "Edit Bill", fontSize: 13),
                  ),
                const PopupMenuItem(
                  value: 'delete',
                  child: WidgetText(
                    text: "Delete",
                    fontSize: 13,
                    textColor: Colors.red,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
