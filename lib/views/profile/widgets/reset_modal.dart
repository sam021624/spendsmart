import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/providers/profile_provider.dart';
import 'package:spendsmart/views/home/navigation_screen.dart';

void showResetConfirmation(BuildContext context, WidgetRef ref) {
  showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const WidgetText(
        text: "Reset All Progress?",
        fontWeight: FontWeight.bold,
      ),
      content: const WidgetText(
        text:
            "This will permanently delete all your envelopes, bills, transactions, wallets, and goals. This action cannot be undone.",
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const WidgetText(text: "Cancel"),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.red),
          onPressed: () async {
            Navigator.pop(dialogContext);
            await ref.read(profileServiceProvider).resetUserProgress(context, ref);
            if (context.mounted) {
              context.pushAndClear(const NavigationScreen());
            }
          },
          child: const WidgetText(text: "Confirm", textColor: Colors.white),
        ),
      ],
    ),
  );
}
