import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/helper/date_formatter.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/models/bill_model.dart';
import 'package:spendsmart/models/envelope_model.dart';
import 'package:spendsmart/providers/bill_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/views/envelope/widgets/edit_bill_modal.dart';

class PlanBillsScreen extends ConsumerWidget {
  const PlanBillsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final billsAsync = ref.watch(allBillsStreamProvider);
    final envelopesAsync = ref.watch(envelopesStreamProvider);

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(
          text: 'Bills',
          fontWeight: FontWeight.bold,
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateBillModal(context, ref),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Ionicons.add, size: 18),
        label: const Text('Add Bill'),
      ),
      body: billsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (bills) {
          if (bills.isEmpty) {
            return _buildEmptyState();
          }

          final unpaid = bills.where((b) => !b.isPaid).toList()
            ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
          final paid = bills.where((b) => b.isPaid).toList();

          final envelopes = envelopesAsync.value ?? [];

          return ListView(
            padding: EdgeInsets.all(16.w),
            children: [
              if (unpaid.isNotEmpty) ...[
                WidgetText(
                  text: 'Upcoming',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
                  textColor: Colors.grey,
                ),
                SizedBox(height: 8.h),
                ...unpaid.map((bill) => _buildBillCard(
                      context, ref, bill, envelopes)),
                SizedBox(height: 20.h),
              ],
              if (paid.isNotEmpty) ...[
                WidgetText(
                  text: 'Paid',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
                  textColor: Colors.grey,
                ),
                SizedBox(height: 8.h),
                ...paid.map((bill) => _buildBillCard(
                      context, ref, bill, envelopes)),
              ],
              SizedBox(height: 80.h),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Ionicons.receipt_outline, size: 64.sp, color: Colors.grey.shade400),
          SizedBox(height: 16.h),
          WidgetText(
            text: 'No bills yet',
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
          ),
          SizedBox(height: 8.h),
          WidgetText(
            text: 'Add your recurring bills to track\nwhat you owe each month.',
            fontSize: 13.sp,
            textColor: Colors.grey,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildBillCard(
    BuildContext context,
    WidgetRef ref,
    BillModel bill,
    List<EnvelopeModel> envelopes,
  ) {
    final envelope = envelopes
        .where((e) => e.id == bill.envelopeId)
        .firstOrNull;
    final canAfford = envelope != null && envelope.remainingAmount >= bill.amount;

    return Container(
      margin: EdgeInsets.only(bottom: 10.h),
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
            if (bill.amount > 0)
              WidgetText(
                text: formatPeso(bill.isPaid ? bill.paidAmount : bill.amount),
                fontSize: 12.sp,
                textColor: bill.isPaid ? Colors.grey : null,
              ),
            WidgetText(
              text: bill.isPaid
                  ? 'Paid'
                  : 'Due: ${formatDate(bill.dueDate)}',
              textColor: bill.isPaid ? Colors.green : Colors.orange,
              fontSize: 11.sp,
            ),
            if (envelope != null && !bill.isPaid)
              WidgetText(
                text: 'From: ${envelope.name}',
                fontSize: 10.sp,
                textColor: Colors.grey,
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
                  text: 'Pay',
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
                  text: 'PAID',
                  fontSize: 9.sp,
                  fontWeight: FontWeight.bold,
                  textColor: Colors.green,
                ),
              ),
            PopupMenuButton<String>(
              icon: const Icon(Ionicons.ellipsis_vertical, size: 18, color: Colors.grey),
              onSelected: (value) {
                if (value == 'edit') showEditBillModal(context, ref, bill);
                if (value == 'delete') _confirmDelete(context, ref, bill);
              },
              itemBuilder: (context) => [
                if (!bill.isPaid)
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Edit'),
                  ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('Delete', style: TextStyle(color: Colors.red)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateBillModal(BuildContext context, WidgetRef ref) async {
    final envelopes = ref.read(envelopesStreamProvider).value ?? [];
    // Filter to bill-type envelopes or show all
    final billEnvelopes = envelopes.where((e) => e.type == 'bill').toList();
    final availableEnvelopes = billEnvelopes.isNotEmpty ? billEnvelopes : envelopes;

    if (availableEnvelopes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Create a bill envelope first in Category Budgets.'),
        ),
      );
      return;
    }

    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2030),
      helpText: 'Select Bill Due Date',
    );

    if (pickedDate == null || !context.mounted) return;

    final nameController = TextEditingController();
    final amountController = TextEditingController();
    EnvelopeModel? selectedEnvelope =
        availableEnvelopes.length == 1 ? availableEnvelopes.first : null;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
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
                  text: 'New Bill',
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                ),
                SizedBox(height: 4.h),
                WidgetText(
                  text: 'Due on: ${formatDate(pickedDate)}',
                  textColor: Colors.blue,
                  fontSize: 12.sp,
                ),
                SizedBox(height: 16.h),
                WidgetTextField(
                  controller: nameController,
                  hintText: 'Bill name (e.g. Electricity)',
                  iconData: Ionicons.receipt_outline,
                ),
                SizedBox(height: 12.h),
                WidgetTextField(
                  controller: amountController,
                  hintText: 'Estimated amount (optional)',
                  prefixText: '₱ ',
                  inputFormatters: [CurrencyInputFormatter()],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  iconData: Ionicons.cash_outline,
                ),
                SizedBox(height: 12.h),

                // Envelope selection
                const WidgetText(text: 'Deduct from envelope', fontWeight: FontWeight.w500),
                SizedBox(height: 8.h),
                Wrap(
                  spacing: 8.w,
                  runSpacing: 8.h,
                  children: availableEnvelopes.map((env) {
                    final isSelected = selectedEnvelope?.id == env.id;
                    return GestureDetector(
                      onTap: () => setModalState(() => selectedEnvelope = env),
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary.withValues(alpha: 0.15)
                              : Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(
                            color: isSelected ? AppColors.primary : Colors.transparent,
                            width: 1.5,
                          ),
                        ),
                        child: WidgetText(
                          text: env.name,
                          fontSize: 12.sp,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          textColor: isSelected ? AppColors.primary : null,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                SizedBox(height: 20.h),
                WidgetButton(
                  text: 'Save Bill',
                  onPressed: (nameController.text.trim().isEmpty || selectedEnvelope == null)
                      ? null
                      : () async {
                          final name = nameController.text.trim();
                          final amount = CurrencyInputFormatter.parse(amountController.text);
                          final service = ref.read(billServiceProvider);
                          if (service != null) {
                            await service.addBill(
                              name: name,
                              dueDate: pickedDate,
                              envelopeId: selectedEnvelope!.id,
                              amount: amount,
                            );
                            if (context.mounted) Navigator.pop(context);
                          }
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _confirmPayment(BuildContext context, WidgetRef ref, BillModel bill) {
    final amountController = TextEditingController(
      text: bill.amount > 0 ? bill.amount.toStringAsFixed(2) : '',
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        title: WidgetText(
          text: 'Pay ${bill.name}',
          fontWeight: FontWeight.bold,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WidgetText(
              text: 'Enter the actual amount paid:',
              fontSize: 12.sp,
              textColor: Colors.grey,
            ),
            SizedBox(height: 12.h),
            WidgetTextField(
              controller: amountController,
              hintText: '0.00',
              prefixText: '₱ ',
              inputFormatters: [CurrencyInputFormatter()],
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              iconData: Ionicons.cash_outline,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () async {
              final amount = CurrencyInputFormatter.parse(amountController.text);
              if (amount <= 0) return;
              Navigator.pop(context);
              final service = ref.read(billServiceProvider);
              if (service != null) {
                await service.payBill(bill: bill, actualAmount: amount);
              }
            },
            child: const WidgetText(text: 'Confirm', textColor: Colors.white),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref, BillModel bill) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Bill'),
        content: Text('Delete "${bill.name}"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final service = ref.read(billServiceProvider);
              if (service != null) {
                await service.deleteBill(
                  billId: bill.id,
                  envelopeId: bill.envelopeId,
                  amount: bill.paidAmount,
                  isPaid: bill.isPaid,
                );
              }
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
