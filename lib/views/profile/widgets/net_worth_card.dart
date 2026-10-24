import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/providers/balance_provider.dart';

/// A card that displays the user's total balance across all wallets and linked banks.
class NetWorthCard extends ConsumerWidget {
  const NetWorthCard({super.key, this.isBalanceVisible = true});

  final bool isBalanceVisible;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totalBalance = ref.watch(totalAvailableProvider);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Label
          WidgetText(
            text: 'Total Balance',
            fontSize: 12.sp,
            textColor: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          SizedBox(height: 4.h),

          // Balance value
          WidgetText(
            text: formatPrivatePeso(totalBalance, isVisible: isBalanceVisible),
            fontSize: 28.sp,
            fontWeight: FontWeight.bold,
          ),
        ],
      ),
    );
  }
}
