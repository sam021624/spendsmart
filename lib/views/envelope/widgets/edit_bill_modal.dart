import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/common/helper/date_formatter.dart';
import 'package:spendsmart/models/bill_model.dart';
import 'package:spendsmart/providers/bill_provider.dart';

void showEditBillModal(
  BuildContext context,
  WidgetRef ref,
  BillModel bill,
) async {
  final nameController = TextEditingController(text: bill.name);
  final amountController = TextEditingController(text: bill.amount.toString());
  DateTime selectedDate = bill.dueDate;

  if (context.mounted) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
      ),
      builder: (context) => StatefulBuilder(
        // StatefulBuilder allows the date text to update
        builder: (context, setModalState) => Padding(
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
                text: "Edit Bill Details",
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 16.h),
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: selectedDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setModalState(() => selectedDate = picked);
                  }
                },
                child: Container(
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Row(
                    children: [
                      const Icon(Ionicons.calendar_outline, color: Colors.blue),
                      SizedBox(width: 12.w),
                      WidgetText(text: "Due: ${formatDate(selectedDate)}"),
                    ],
                  ),
                ),
              ),

              SizedBox(height: 16.h),
              WidgetTextField(
                controller: nameController,
                hintText: 'Bill Name',
                iconData: Ionicons.receipt_outline,
              ),
              SizedBox(height: 12.h),
              WidgetTextField(
                controller: amountController,
                hintText: 'Amount',
                prefixText: "₱ ",
                inputFormatters: [CurrencyInputFormatter()],
                keyboardType: TextInputType.number,
                iconData: Ionicons.cash_outline,
              ),
              SizedBox(height: 24.h),

              WidgetButton(
                text: 'Update Bill',
                onPressed: () async {
                  final service = ref.read(billServiceProvider);
                  await service?.updateBill(
                    billId: bill.id,
                    name: nameController.text.trim(),
                    amount: CurrencyInputFormatter.parse(amountController.text),
                    dueDate: selectedDate,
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
}
