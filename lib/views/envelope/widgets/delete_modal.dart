import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/providers/envelop_provider.dart';

void confirmDeleteEnvelope(
  BuildContext context,
  WidgetRef ref,
  String envelopeId, {
  bool popAfterDelete = false,
}) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text("Delete Envelope?"),
      content: const Text(
        "This will permanently remove this envelope and all its history. This cannot be undone.",
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () async {
            // Call your service to delete
            await ref.read(envelopeServiceProvider)!.deleteEnvelope(envelopeId);
            if (context.mounted) {
              Navigator.pop(context); // Close dialog
              if (popAfterDelete) {
                Navigator.pop(context); // Go back to EnvelopeScreen
              }
            }
          },
          child: const Text("Delete", style: TextStyle(color: Colors.white)),
        ),
      ],
    ),
  );
}
