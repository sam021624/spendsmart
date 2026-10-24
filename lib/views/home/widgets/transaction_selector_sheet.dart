import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/views/chatbot/chatbot_screen.dart';
import 'package:spendsmart/views/home/widgets/transfer_modal.dart';
import 'package:spendsmart/views/home/widgets/income_modal.dart';
import 'package:spendsmart/views/home/widgets/expense_modal.dart';

/// Shows the TransactionSelectorSheet as a modal bottom sheet.
///
/// Returns without changes if the user dismisses without selecting an option.
Future<void> showTransactionSelectorSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
    ),
    builder: (context) => const TransactionSelectorSheet(),
  );
}

/// A bottom sheet presenting three transaction options:
/// Transfer, Income, and Expense.
class TransactionSelectorSheet extends StatelessWidget {
  const TransactionSelectorSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.7,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 20.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            WidgetText(
              text: 'New Transaction',
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
            ),
            SizedBox(height: 16.h),
            _TransactionOption(
              icon: Ionicons.chatbubble_ellipses_outline,
              title: 'Chat',
              subtitle: 'Ask the AI chatbot for help',
              onTap: () {
                Navigator.pop(context);
                context.navigateTo(const ChatbotScreen());
              },
            ),
            SizedBox(height: 8.h),
            _TransactionOption(
              icon: Ionicons.swap_horizontal_outline,
              title: 'Transfer',
              subtitle: 'Move money between debit accounts',
              onTap: () {
                Navigator.pop(context);
                showTransferModal(context);
              },
            ),
            SizedBox(height: 8.h),
            _TransactionOption(
              icon: Ionicons.arrow_down_outline,
              title: 'Income',
              subtitle: 'Record new money coming in',
              onTap: () {
                Navigator.pop(context);
                showIncomeModal(context);
              },
            ),
            SizedBox(height: 8.h),
            _TransactionOption(
              icon: Ionicons.arrow_up_outline,
              title: 'Expense',
              subtitle: 'Log spending from a wallet or card',
              onTap: () {
                Navigator.pop(context);
                showExpenseModal(context);
              },
            ),
            SizedBox(height: 8.h),
          ],
        ),
        ),
      ),
    );
  }
}

class _TransactionOption extends StatelessWidget {
  const _TransactionOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: Colors.grey.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 24.sp, color: Theme.of(context).colorScheme.primary),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WidgetText(
                    text: title,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  SizedBox(height: 2.h),
                  WidgetText(
                    text: subtitle,
                    fontSize: 12.sp,
                    textColor: Colors.grey.shade600,
                  ),
                ],
              ),
            ),
            Icon(
              Ionicons.chevron_forward_outline,
              size: 18.sp,
              color: Colors.grey.shade400,
            ),
          ],
        ),
      ),
    );
  }
}
