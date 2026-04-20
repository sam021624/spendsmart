import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/views/envelope/widgets/subscription_modal.dart';

class TrialExpiredGate extends StatelessWidget {
  const TrialExpiredGate({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(32.w),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: EdgeInsets.all(24.w),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Ionicons.lock_closed,
                  size: 48.sp,
                  color: Colors.amber,
                ),
              ),
              SizedBox(height: 24.h),
              WidgetText(
                text: "Your free trial has ended",
                fontSize: 22.sp,
                fontWeight: FontWeight.bold,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 12.h),
              WidgetText(
                text:
                    "You've used your 30-day free trial. Upgrade to Premium to continue using SpendSmart and keep all your data.",
                fontSize: 13.sp,
                textColor: Colors.grey,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 32.h),
              _buildFeatureRow(Ionicons.wallet_outline, "Envelope budgeting"),
              _buildFeatureRow(
                Ionicons.chatbubble_ellipses_outline,
                "AI Expense Logger",
              ),
              _buildFeatureRow(Ionicons.analytics_outline, "Smart Suggestions"),
              _buildFeatureRow(Ionicons.trophy_outline, "Savings Goals"),
              _buildFeatureRow(Ionicons.receipt_outline, "Bill Tracking"),
              SizedBox(height: 32.h),
              WidgetButton(
                text: "Upgrade to Premium",
                onPressed: () => handleGoPremium(context),
                color: AppColors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureRow(IconData icon, String label) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6.h),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          SizedBox(width: 12.w),
          WidgetText(text: label, fontSize: 13.sp),
        ],
      ),
    );
  }
}
