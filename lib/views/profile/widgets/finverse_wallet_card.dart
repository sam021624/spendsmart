import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/views/bank_linking/bank_dashboard_screen.dart';

/// A read-only card displaying the user's linked Finverse bank account.
/// Tapping navigates to the Bank Dashboard screen.
class FinverseWalletCard extends ConsumerWidget {
  const FinverseWalletCard({
    super.key,
    required this.bankName,
    required this.accountNumber,
    required this.finverseBalance,
    this.lastSyncedAt,
  });

  final String bankName;
  final String accountNumber;
  final AsyncValue<double?> finverseBalance;
  final DateTime? lastSyncedAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool hasError = finverseBalance is AsyncError;

    return GestureDetector(
      onTap: () => context.navigateTo(const BankDashboardScreen()),
      child: Container(
        width: 200.w,
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1B2F),
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top row: bank icon + warning indicator if error
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  Ionicons.business_outline,
                  color: Colors.white,
                  size: 24.sp,
                ),
                if (hasError)
                  Icon(
                    Ionicons.warning_outline,
                    color: Colors.amber,
                    size: 18.sp,
                  ),
              ],
            ),
            const Spacer(),

            // Bank name
            WidgetText(
              text: bankName,
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              textColor: Colors.white,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
            SizedBox(height: 2.h),

            // Account number
            WidgetText(
              text: accountNumber,
              fontSize: 11.sp,
              textColor: Colors.white70,
            ),
            SizedBox(height: 8.h),

            // Balance label
            WidgetText(
              text: 'BALANCE',
              fontSize: 10.sp,
              fontWeight: FontWeight.w500,
              textColor: Colors.white60,
            ),
            SizedBox(height: 2.h),

            // Balance value or loading/error state
            finverseBalance.when(
              data: (balance) => WidgetText(
                text: balance != null ? formatPeso(balance) : '---',
                fontSize: 16.sp,
                fontWeight: FontWeight.bold,
                textColor: Colors.white,
              ),
              loading: () => SizedBox(
                width: 16.w,
                height: 16.h,
                child: const CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white70,
                ),
              ),
              error: (_, __) => WidgetText(
                text: 'Could not refresh',
                fontSize: 11.sp,
                textColor: Colors.amber,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
