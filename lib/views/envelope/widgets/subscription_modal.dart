import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/subscription_plan_model.dart';
import 'package:spendsmart/views/checkout/presentation/checkout_screen.dart';

Future<void> handleGoPremium(BuildContext context) async {
  // First show the benefits screen
  final proceed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
    ),
    builder: (context) => SafeArea(
      child: Padding(
        padding: EdgeInsets.all(24.w),
        child: FutureBuilder<DocumentSnapshot>(
          future: FirebaseFirestore.instance
              .collection('config')
              .doc('premium_content')
              .get(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Padding(
                padding: EdgeInsets.symmetric(vertical: 32.h),
                child: const Center(child: CircularProgressIndicator()),
              );
            }

            final data =
                snapshot.data?.data() as Map<String, dynamic>? ?? {};
            final title = data['title'] as String? ?? 'Go Premium';
            final subtitle = data['subTitle'] as String? ??
                'Unlock all features and take full control of your finances.';
            final benefits =
                List<String>.from(data['benefits'] ?? <String>[]);
            final buttonText = data['buttonText'] as String? ?? 'See Plans';

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WidgetText(
                  text: title,
                  fontSize: 22.sp,
                  fontWeight: FontWeight.bold,
                ),
                SizedBox(height: 8.h),
                WidgetText(
                  text: subtitle,
                  fontSize: 14.sp,
                  textColor: AppColors.darkGrey,
                ),
                SizedBox(height: 20.h),
                ...benefits.map(
                  (benefit) => Padding(
                    padding: EdgeInsets.only(bottom: 12.h),
                    child: _buildBenefitItem(
                      _iconForBenefit(benefit),
                      benefit,
                    ),
                  ),
                ),
                SizedBox(height: 12.h),
                SizedBox(
                  width: double.infinity,
                  height: 48.h,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    child: WidgetText(
                      text: buttonText,
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                      textColor: AppColors.white,
                    ),
                  ),
                ),
                SizedBox(height: 8.h),
              ],
            );
          },
        ),
      ),
    ),
  );

  if (proceed != true || !context.mounted) return;

  // Then show the plan picker
  final plan = await showModalBottomSheet<String>(
    context: context,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
    ),
    builder: (context) => SafeArea(
      child: Padding(
        padding: EdgeInsets.all(20.w),
        child: FutureBuilder<DocumentSnapshot>(
          future: FirebaseFirestore.instance
              .collection('config')
              .doc('plan_pricing')
              .get(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Padding(
                padding: EdgeInsets.symmetric(vertical: 32.h),
                child: const Center(child: CircularProgressIndicator()),
              );
            }

            final data = snapshot.data?.data() as Map<String, dynamic>?;
            final monthlyPrice = (data?['monthly'] ?? 99).toDouble();
            final annualPrice = (data?['annual'] ?? 999).toDouble();

            final monthlySavings =
                ((1 - (annualPrice / 12) / monthlyPrice) * 100).round();
            final savingsLabel =
                monthlySavings > 0 ? 'Save $monthlySavings%' : null;

            final plans = [
              SubscriptionPlanModel(
                id: 'monthly',
                name: 'Monthly',
                price: monthlyPrice,
                billingPeriod: 'month',
                benefits: [],
              ),
              SubscriptionPlanModel(
                id: 'annual',
                name: 'Annual',
                price: annualPrice,
                billingPeriod: 'year',
                benefits: [],
                savingsLabel: savingsLabel,
              ),
            ];

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WidgetText(
                  text: "Choose a Plan",
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                ),
                SizedBox(height: 16.h),
                ...plans.map(
                  (p) => Padding(
                    padding: EdgeInsets.only(bottom: 8.h),
                    child: _buildPlanTile(
                      context,
                      title: p.name,
                      price: p.billingPeriod == 'year'
                          ? 'PHP ${p.price.toInt()} / year  •  ${p.savingsLabel ?? ''}'
                          : 'PHP ${p.price.toInt()} / month',
                      plan: p.id,
                      highlight: p.billingPeriod == 'year',
                    ),
                  ),
                ),
                SizedBox(height: 8.h),
              ],
            );
          },
        ),
      ),
    ),
  );

  if (plan == null || !context.mounted) return;

  try {
    final callable = FirebaseFunctions.instance.httpsCallable('createCheckout');
    final result = await callable.call({'plan': plan});
    final url = result.data['checkoutUrl'] as String;
    final transactionId = result.data['txId'] as String;
    if (context.mounted) {
      context.navigateTo(
        CheckoutScreen(checkoutUrl: url, transactionId: transactionId),
      );
    }
  } catch (e) {
    debugPrint('Checkout error: $e');
    if (context.mounted) {
      WidgetSnackbar.showError(context: context, message: e.toString());
    }
  }
}

Widget _buildBenefitItem(IconData icon, String text) {
  return Row(
    children: [
      Icon(icon, size: 22.sp, color: AppColors.primary),
      SizedBox(width: 12.w),
      Expanded(
        child: WidgetText(
          text: text,
          fontSize: 14.sp,
          fontWeight: FontWeight.w500,
        ),
      ),
    ],
  );
}

IconData _iconForBenefit(String benefit) {
  final lower = benefit.toLowerCase();
  if (lower.contains('ai') || lower.contains('assistant')) {
    return Ionicons.sparkles_outline;
  } else if (lower.contains('bank') || lower.contains('link')) {
    return Ionicons.link_outline;
  } else if (lower.contains('unlimited') || lower.contains('envelope')) {
    return Ionicons.infinite_outline;
  } else if (lower.contains('insight') || lower.contains('analytics') || lower.contains('spending')) {
    return Ionicons.analytics_outline;
  }
  return Ionicons.checkmark_circle_outline;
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
