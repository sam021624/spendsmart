import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/bill_model.dart';
import 'package:spendsmart/providers/bill_provider.dart';

void confirmDeleteBill(
  BuildContext context,
  WidgetRef ref,
  BillModel bill,
  String envelopeId,
) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: const WidgetText(
        text: "Delete Bill?",
        fontWeight: FontWeight.bold,
      ),
      content: WidgetText(
        text: "Are you sure you want to delete '${bill.name}'?",
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const WidgetText(text: "Cancel", textColor: Colors.grey),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () async {
            try {
              final service = ref.read(billServiceProvider);

              debugPrint(
                "Deleting Bill: ${bill.id} from Envelope: $envelopeId",
              );

              await service?.deleteBill(
                billId: bill.id,
                envelopeId: envelopeId,
                amount: bill.amount,
                isPaid: bill.isPaid,
              );

              if (context.mounted) Navigator.pop(context);
            } catch (e) {
              debugPrint("DELETE FAILED: $e");
            }
          },
          child: const WidgetText(text: "Delete", textColor: Colors.white),
        ),
      ],
    ),
  );
}
