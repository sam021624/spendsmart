import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/services/export_service.dart';
import 'package:spendsmart/views/envelope/widgets/subscription_modal.dart';
import 'package:spendsmart/views/insights/widgets/transaction_history_widget.dart';
import 'package:spendsmart/views/profile/widgets/delete_account_modal.dart';

class TrialExpiredGate extends ConsumerWidget {
  const TrialExpiredGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: FutureBuilder<DocumentSnapshot>(
          future: FirebaseFirestore.instance
              .collection('config')
              .doc('trial_expired')
              .get(),
          builder: (context, snapshot) {
            final data =
                snapshot.data?.data() as Map<String, dynamic>? ?? {};
            final title =
                data['title'] as String? ?? 'Your free trial has ended';
            final subtitle = data['subtitle'] as String? ??
                "You've used your 30-day free trial. Upgrade to Premium to continue using SpendSmart and keep all your data.";
            final features = List<String>.from(data['features'] ?? <String>[
              'Envelope budgeting',
              'AI Expense Logger',
              'Smart Suggestions',
              'Savings Goals',
              'Bill Tracking',
            ]);
            final buttonText =
                data['buttonText'] as String? ?? 'Upgrade to Premium';

            return SingleChildScrollView(
              padding: EdgeInsets.all(32.w),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(height: 40.h),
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
                    text: title,
                    fontSize: 22.sp,
                    fontWeight: FontWeight.bold,
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 12.h),
                  WidgetText(
                    text: subtitle,
                    fontSize: 13.sp,
                    textColor: Colors.grey,
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 32.h),
                  ...features.map(
                    (feature) => _buildFeatureRow(
                      _iconForFeature(feature),
                      feature,
                    ),
                  ),
                  SizedBox(height: 32.h),
                  WidgetButton(
                    text: buttonText,
                    onPressed: () => handleGoPremium(context),
                    color: AppColors.primary,
                  ),
                  SizedBox(height: 32.h),
                  Divider(color: Colors.grey.withValues(alpha: 0.3)),
                  SizedBox(height: 16.h),
                  WidgetText(
                    text: "Not ready to upgrade?",
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                  ),
                  SizedBox(height: 4.h),
                  WidgetText(
                    text:
                        "You can export your data or delete your account.",
                    fontSize: 12.sp,
                    textColor: Colors.grey,
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 16.h),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _exportData(context, ref),
                      icon: Icon(Ionicons.download_outline, size: 18.sp),
                      label: const Text("Export My Data"),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 12.h),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => showDeleteAccountModal(context, ref),
                      icon: Icon(Ionicons.trash_outline, size: 18.sp),
                      label: const Text("Delete Account"),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.red,
                        side: const BorderSide(color: AppColors.red),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 24.h),
                ],
              ),
            );
          },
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

  IconData _iconForFeature(String feature) {
    final lower = feature.toLowerCase();
    if (lower.contains('envelope') || lower.contains('budget')) {
      return Ionicons.wallet_outline;
    } else if (lower.contains('ai') || lower.contains('logger')) {
      return Ionicons.chatbubble_ellipses_outline;
    } else if (lower.contains('smart') || lower.contains('suggestion') || lower.contains('insight')) {
      return Ionicons.analytics_outline;
    } else if (lower.contains('saving') || lower.contains('goal')) {
      return Ionicons.trophy_outline;
    } else if (lower.contains('bill') || lower.contains('track') || lower.contains('receipt')) {
      return Ionicons.receipt_outline;
    } else if (lower.contains('bank') || lower.contains('link')) {
      return Ionicons.link_outline;
    }
    return Ionicons.checkmark_circle_outline;
  }

  Future<void> _exportData(BuildContext context, WidgetRef ref) async {
    try {
      final transactionsAsync = await ref.read(allWalletTransactionsProvider.future);

      if (transactionsAsync.isEmpty) {
        if (context.mounted) {
          WidgetSnackbar.showError(
            context: context,
            message: 'No transactions to export.',
          );
        }
        return;
      }

      await ExportService.exportTransactionsToCSV(
        transactions: transactionsAsync,
        periodLabel: 'All Time',
      );
    } catch (e) {
      if (context.mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: 'Failed to export data: $e',
        );
      }
    }
  }
}
