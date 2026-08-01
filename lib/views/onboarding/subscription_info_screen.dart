import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/subscription_plan_model.dart';
import 'package:spendsmart/providers/onboarding_step_provider.dart';
import 'package:spendsmart/views/envelope/widgets/subscription_modal.dart';
import 'package:spendsmart/views/onboarding/wallet_setup_screen.dart';

class SubscriptionInfoScreen extends ConsumerWidget {
  const SubscriptionInfoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onboardingState = ref.watch(onboardingStepProvider);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
          child: FutureBuilder<List<DocumentSnapshot>>(
            future: Future.wait([
              FirebaseFirestore.instance
                  .collection('config')
                  .doc('premium_content')
                  .get(),
              FirebaseFirestore.instance
                  .collection('config')
                  .doc('plan_pricing')
                  .get(),
            ]),
            builder: (context, snapshot) {
              final contentData =
                  snapshot.data?[0].data() as Map<String, dynamic>? ?? {};
              final pricingData =
                  snapshot.data?[1].data() as Map<String, dynamic>? ?? {};

              final trialTitle =
                  contentData['trialTitle'] as String? ?? 'Your Free Trial';
              final trialDays = contentData['trialDays'] ?? 30;
              final trialSubtitle = contentData['trialSubtitle'] as String? ??
                  'of premium features free!';
              final benefits =
                  List<String>.from(contentData['benefits'] ?? <String>[]);

              final monthlyPrice =
                  (pricingData['monthly'] ?? 99).toDouble();
              final annualPrice =
                  (pricingData['annual'] ?? 999).toDouble();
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Progress indicator
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4.r),
                    child: LinearProgressIndicator(
                      value: (onboardingState.currentStep + 1) /
                          onboardingState.totalSteps,
                      backgroundColor: AppColors.grey.withValues(alpha: 0.3),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.primary,
                      ),
                      minHeight: 4.h,
                      semanticsLabel:
                          'Step ${onboardingState.currentStep + 1} of ${onboardingState.totalSteps}',
                    ),
                  ),
                  SizedBox(height: 32.h),

                  // Header
                  WidgetText(
                    text: trialTitle,
                    fontSize: 24.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  SizedBox(height: 8.h),
                  RichText(
                    text: TextSpan(
                      style:
                          TextStyle(fontSize: 16.sp, color: AppColors.darkGrey),
                      children: [
                        const TextSpan(text: 'Enjoy '),
                        TextSpan(
                          text: '$trialDays days',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                            fontSize: 16.sp,
                          ),
                        ),
                        TextSpan(text: ' $trialSubtitle'),
                      ],
                    ),
                  ),
                  SizedBox(height: 8.h),

                  // Subtext
                  WidgetText(
                    text: 'Your trial begins after verifying your email',
                    fontSize: 13.sp,
                    textColor: AppColors.darkGrey,
                  ),
                  SizedBox(height: 24.h),

                  // Benefits list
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

                  // Plan cards
                  ...plans.map((plan) => Padding(
                        padding: EdgeInsets.only(bottom: 12.h),
                        child: _buildPlanCard(context, plan),
                      )),

                  const Spacer(),

                  // Subscribe Now button
                  SizedBox(
                    width: double.infinity,
                    height: 48.h,
                    child: ElevatedButton(
                      onPressed: () => handleGoPremium(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: WidgetText(
                        text: 'Subscribe Now',
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        textColor: AppColors.white,
                      ),
                    ),
                  ),
                  SizedBox(height: 12.h),

                  // Skip for Now button
                  SizedBox(
                    width: double.infinity,
                    height: 48.h,
                    child: TextButton(
                      onPressed: () {
                        ref.read(onboardingStepProvider.notifier).nextStep();
                        context.navigateTo(const WalletSetupScreen());
                      },
                      child: WidgetText(
                        text: 'Skip for Now',
                        fontSize: 14.sp,
                        textColor: AppColors.darkGrey,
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
    } else if (lower.contains('insight') ||
        lower.contains('analytics') ||
        lower.contains('spending')) {
      return Ionicons.analytics_outline;
    }
    return Ionicons.checkmark_circle_outline;
  }

  Widget _buildPlanCard(BuildContext context, SubscriptionPlanModel plan) {
    final isAnnual = plan.billingPeriod == 'year';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: isAnnual
            ? Colors.amber.withValues(alpha: 0.1)
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: isAnnual
              ? Colors.amber
              : Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WidgetText(
                text: plan.name,
                fontSize: 15.sp,
                fontWeight: FontWeight.bold,
                textColor: Theme.of(context).colorScheme.onSurface,
              ),
              if (plan.savingsLabel != null) ...[
                SizedBox(height: 4.h),
                WidgetText(
                  text: plan.savingsLabel!,
                  fontSize: 12.sp,
                  textColor: Colors.amber.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ],
            ],
          ),
          WidgetText(
            text: 'PHP ${plan.price.toInt()} / ${plan.billingPeriod}',
            fontSize: 14.sp,
            fontWeight: FontWeight.w600,
            textColor: isAnnual
                ? Colors.amber.shade700
                : Theme.of(context).colorScheme.onSurface,
          ),
        ],
      ),
    );
  }
}
