import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/providers/envelop_provider.dart';

/// Displays a 50/30/20 allocation preview based on the given income amount.
///
/// Shows three rows:
/// - 50% Needs — ₱X.XX
/// - 30% Wants — ₱X.XX
/// - 20% Savings — ₱X.XX
///
/// When there are no Needs or Wants envelopes, a note is shown indicating
/// that the portion will remain unallocated.
class AllocationPreviewWidget extends ConsumerWidget {
  const AllocationPreviewWidget({
    super.key,
    required this.incomeAmount,
  });

  /// The income amount to compute the 50/30/20 allocation from.
  final double incomeAmount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final envelopesAsync = ref.watch(envelopesStreamProvider);
    final envelopes = envelopesAsync.value ?? [];

    final hasNeedsEnvelopes =
        envelopes.any((e) => e.category == 'Needs');
    final hasWantsEnvelopes =
        envelopes.any((e) => e.category == 'Wants');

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
          _AllocationRow(
            label: '50% Needs',
            amount: needsPortion,
          ),
          if (!hasNeedsEnvelopes) ...[
            SizedBox(height: 4.h),
            _UnallocatedNote(
              text: 'No Needs envelopes — will remain unallocated',
            ),
          ],
          SizedBox(height: 6.h),
          _AllocationRow(
            label: '30% Wants',
            amount: wantsPortion,
          ),
          if (!hasWantsEnvelopes) ...[
            SizedBox(height: 4.h),
            _UnallocatedNote(
              text: 'No Wants envelopes — will remain unallocated',
            ),
          ],
          SizedBox(height: 6.h),
          _AllocationRow(
            label: '20% Savings',
            amount: savingsPortion,
          ),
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

class _UnallocatedNote extends StatelessWidget {
  const _UnallocatedNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          Ionicons.information_circle_outline,
          size: 14.sp,
          color: Colors.orange.shade700,
        ),
        SizedBox(width: 4.w),
        Expanded(
          child: WidgetText(
            text: text,
            fontSize: 11.sp,
            textColor: Colors.orange.shade700,
            fontStyle: FontStyle.italic,
          ),
        ),
      ],
    );
  }
}
