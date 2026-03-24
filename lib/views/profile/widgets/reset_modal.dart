import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/providers/profile_provider.dart';

void showResetConfirmation(BuildContext context, WidgetRef ref) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: const WidgetText(
        text: "Reset All Progress?",
        fontWeight: FontWeight.bold,
      ),
      content: const WidgetText(
        text:
            "This will permanently delete all your envelopes, bills, transactions, and goals. This action cannot be undone.",
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const WidgetText(text: "Cancel"),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.red),
          onPressed: () {
            Navigator.pop(context);
            ref.read(profileServiceProvider).resetUserProgress(context, ref);
          },
          child: const WidgetText(text: "Confirm", textColor: Colors.white),
        ),
      ],
    ),
  );
}
