import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/views/bank_linking/unionbank_dashboard_screen.dart';

/// A read-only card displaying the user's linked UnionBank account.
/// Tapping navigates to the Bank Dashboard screen.
class UnionBankWalletCard extends ConsumerWidget {
  const UnionBankWalletCard({
    super.key,
    required this.accountNumber,
    required this.unionBankBalance,
    this.lastSyncedAt,
  });

  final String accountNumber;
  final AsyncValue<double?> unionBankBalance;
  final DateTime? lastSyncedAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool hasError = unionBankBalance is AsyncError;

    return GestureDetector(
      onTap: () => context.navigateTo(const UnionBankDashboardScreen()),
      child: Container(
        width: 200.w,
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: const Color(0xFF1A3D2B), // matches other wallet cards
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top row: bank logo + warning indicator if error
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6.r),
                  child: Image.asset(
                    'assets/icons/unionbank.png',
                    width: 28.w,
                    height: 28.w,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Icon(
                      Ionicons.business_outline,
                      color: Colors.white,
                      size: 24.sp,
                    ),
                  ),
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
              text: 'UnionBank',
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              textColor: Colors.white,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
            SizedBox(height: 2.h),

            // Account number
            WidgetText(
              text: '••••$accountNumber',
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
            unionBankBalance.when(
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
