import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/views/checkout/presentation/checkout_screen.dart';

Future<void> handleGoPremium(BuildContext context) async {
  final plan = await showModalBottomSheet<String>(
    context: context,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
    ),
    builder: (context) => SafeArea(
      child: Padding(
        padding: EdgeInsets.all(20.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WidgetText(
              text: "Choose a Plan",
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
            ),
            SizedBox(height: 16.h),
            _buildPlanTile(
              context,
              title: "Monthly",
              price: "PHP 79 / month",
              plan: "monthly",
            ),
            SizedBox(height: 8.h),
            _buildPlanTile(
              context,
              title: "Annual",
              price: "PHP 799 / year  •  Save 16%",
              plan: "annual",
              highlight: true,
            ),
            SizedBox(height: 8.h),
          ],
        ),
      ),
    ),
  );

  if (plan == null || !context.mounted) return;

  try {
    final callable = FirebaseFunctions.instance.httpsCallable('createCheckout');
    final result = await callable.call({'plan': plan});
    final url = result.data['checkoutUrl'] as String;
    if (context.mounted) context.navigateTo(CheckoutScreen(checkoutUrl: url));
  } catch (e) {
    debugPrint('Checkout error: $e');
    if (context.mounted) {
      WidgetSnackbar.showError(context: context, message: e.toString());
    }
  }
}

Widget _buildPlanTile(
  BuildContext context, {
  required String title,
  required String price,
  required String plan,
  bool highlight = false,
}) {
  return GestureDetector(
    onTap: () => Navigator.pop(context, plan),
    child: Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: highlight
            ? Colors.amber.withValues(alpha: 0.1)
            : Colors.grey.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: highlight ? Colors.amber : Colors.grey.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          WidgetText(text: title, fontWeight: FontWeight.bold, fontSize: 14.sp),
          WidgetText(
            text: price,
            fontSize: 13.sp,
            textColor: highlight ? Colors.amber.shade700 : Colors.grey.shade700,
          ),
        ],
      ),
    ),
  );
}
