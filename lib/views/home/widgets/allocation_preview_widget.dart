import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';

/// Displays a 50/30/20 allocation preview based on the given income amount.
///
/// Shows three rows:
/// - 50% Needs — ₱X.XX
/// - 30% Wants — ₱X.XX
/// - 20% Savings — ₱X.XX
class AllocationPreviewWidget extends ConsumerWidget {
  const AllocationPreviewWidget({
    super.key,
    required this.incomeAmount,
  });

  /// The income amount to compute the 50/30/20 allocation from.
  final double incomeAmount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final needsPortion = _roundToTwo(incomeAmount * 0.50);
    final wantsPortion = _roundToTwo(incomeAmount * 0.30);
    final savingsPortion = _roundToTwo(incomeAmount * 0.20);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? Colors.grey.shade800 : Colors.grey.shade100;

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WidgetText(
            text: '50/30/20 Allocation Preview',
            fontSize: 13.sp,
            fontWeight: FontWeight.w600,
          ),
          SizedBox(height: 8.h),
          _AllocationRow(label: '50% Needs', amount: needsPortion),
          SizedBox(height: 6.h),
          _AllocationRow(label: '30% Wants', amount: wantsPortion),
          SizedBox(height: 6.h),
          _AllocationRow(label: '20% Savings', amount: savingsPortion),
        ],
      ),
    );
  }

  double _roundToTwo(double value) {
    return double.parse(value.toStringAsFixed(2));
  }
}

class _AllocationRow extends StatelessWidget {
  const _AllocationRow({
    required this.label,
    required this.amount,
  });

  final String label;
  final double amount;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        WidgetText(
          text: label,
          fontSize: 13.sp,
        ),
        WidgetText(
          text: '— ${formatPeso(amount)}',
          fontSize: 13.sp,
          fontWeight: FontWeight.w500,
        ),
      ],
    );
  }
}
