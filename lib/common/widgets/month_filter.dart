import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';

class MonthFilter extends StatelessWidget {
  const MonthFilter({
    super.key,
    required this.selectedMonth,
    required this.onTap,
  });

  final DateTime selectedMonth;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Ionicons.calendar_outline,
                color: AppColors.primary,
                size: 20.sp,
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: WidgetText(
                  text:
                      'Created in: ${DateFormat('MMMM yyyy').format(selectedMonth)}',
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Icon(Ionicons.chevron_down_outline),
            ],
          ),
        ),
      ),
    );
  }
}
