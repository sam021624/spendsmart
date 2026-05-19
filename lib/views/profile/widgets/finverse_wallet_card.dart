import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:intl/intl.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';

/// A read-only card displaying the user's linked Finverse bank account.
///
/// Shows bank name, masked account number, fetched balance, and last synced
/// timestamp. Displays a warning icon when the balance fetch has failed
/// (i.e. [finverseBalance] is an [AsyncError]).
///
/// No edit or delete affordances are provided — this card is read-only.
class FinverseWalletCard extends ConsumerWidget {
  const FinverseWalletCard({
    super.key,
    required this.bankName,
    required this.accountNumber,
    required this.finverseBalance,
    this.lastSyncedAt,
  });

  /// The name of the linked bank (e.g. "BPI", "UnionBank").
  final String bankName;

  /// The masked account number (e.g. "****1234").
  final String accountNumber;

  /// The async balance value fetched from the getBankData Cloud Function.
  final AsyncValue<double?> finverseBalance;

  /// The last time the balance was successfully synced.
  final DateTime? lastSyncedAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool hasError = finverseBalance is AsyncError;

    return Container(
      width: 200.w,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1B2F),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top row: bank icon + warning indicator if error
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(
                Ionicons.business_outline,
                color: Colors.white,
                size: 28.sp,
              ),
              if (hasError)
                Icon(
                  Ionicons.warning_outline,
                  color: Colors.amber,
                  size: 20.sp,
                ),
            ],
          ),
          SizedBox(height: 12.h),

          // Bank name
          WidgetText(
            text: bankName,
            fontSize: 14.sp,
            fontWeight: FontWeight.w600,
            textColor: Colors.white,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
          SizedBox(height: 4.h),

          // Account number
          WidgetText(
            text: accountNumber,
            fontSize: 11.sp,
            textColor: Colors.white70,
          ),
          SizedBox(height: 12.h),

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
              fontSize: 18.sp,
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
              fontSize: 12.sp,
              textColor: Colors.amber,
            ),
          ),
          SizedBox(height: 8.h),

          // Last synced timestamp
          WidgetText(
            text: 'Synced: ${_formatLastSynced(lastSyncedAt)}',
            fontSize: 10.sp,
            textColor: Colors.white54,
          ),
        ],
      ),
    );
  }

  /// Formats the last synced timestamp into a human-readable relative string.
  String _formatLastSynced(DateTime? dateTime) {
    if (dateTime == null) return 'Never';

    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inSeconds < 60) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return DateFormat('MMM d, yyyy').format(dateTime);
    }
  }
}
