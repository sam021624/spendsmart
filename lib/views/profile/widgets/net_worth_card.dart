import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/providers/wallet_provider.dart';

/// A card that displays the user's total balance across all wallets.
class NetWorthCard extends ConsumerWidget {
  const NetWorthCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch the state so the widget rebuilds when wallets load
    ref.watch(walletNotifierProvider);
    final notifier = ref.read(walletNotifierProvider.notifier);
    final totalBalance = notifier.netWorth;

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
            text: formatPeso(totalBalance),
            fontSize: 28.sp,
            fontWeight: FontWeight.bold,
          ),
        ],
      ),
    );
  }
}
