import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/providers/profile_provider.dart';

/// Entry point — shows schedule dialog or cancel dialog depending on state.
void showDeleteAccountModal(
  BuildContext context,
  WidgetRef ref, {
  bool isDeletionScheduled = false,
  int deletionDaysLeft = 0,
}) {
  if (isDeletionScheduled) {
    _showCancelDeletionDialog(context, ref, deletionDaysLeft);
    return;
  }

  final firebaseUser = FirebaseAuth.instance.currentUser;
  if (firebaseUser == null) return;

  final isGoogleUser = firebaseUser.providerData.any(
    (p) => p.providerId == 'google.com',
  );

  if (isGoogleUser) {
    _showGoogleScheduleDialog(context, ref);
  } else {
    _showPasswordScheduleDialog(context, ref);
  }
}

// ── Schedule dialogs ──────────────────────────────────────────────────────────

void _showGoogleScheduleDialog(BuildContext context, WidgetRef ref) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
      title: Row(
        spacing: 8.w,
        children: [
          Icon(Ionicons.trash_outline, color: AppColors.red, size: 20.sp),
          const WidgetText(text: "Delete Account", fontWeight: FontWeight.bold),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const WidgetText(
            text:
                "Your account will be scheduled for deletion in 30 days. You can cancel anytime before then.",
          ),
          SizedBox(height: 12.h),
          _warningBox(
            "After 30 days, your account and all data will be permanently removed and cannot be recovered.",
          ),
          SizedBox(height: 8.h),
          _infoBox(
            "You'll be asked to sign in with Google to confirm your identity.",
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const WidgetText(text: "Cancel"),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.red),
          onPressed: () {
            Navigator.pop(ctx);
            ref
                .read(profileServiceProvider)
                .scheduleAccountDeletion(context, ref);
          },
          child: const WidgetText(
            text: "Schedule Deletion",
            textColor: Colors.white,
          ),
        ),
      ],
    ),
  );
}

void _showPasswordScheduleDialog(BuildContext context, WidgetRef ref) {
  final passwordController = TextEditingController();
  bool obscure = true;
  bool isLoading = false;

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
        ),
        title: Row(
          spacing: 8.w,
          children: [
            Icon(Ionicons.trash_outline, color: AppColors.red, size: 20.sp),
            const WidgetText(
              text: "Delete Account",
              fontWeight: FontWeight.bold,
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const WidgetText(
              text:
                  "Your account will be scheduled for deletion in 30 days. You can cancel anytime before then.",
            ),
            SizedBox(height: 10.h),
            _warningBox(
              "After 30 days, your account and all data will be permanently removed and cannot be recovered.",
            ),
            SizedBox(height: 14.h),
            const WidgetText(
              text: "Enter your password to confirm:",
              fontWeight: FontWeight.w600,
            ),
            SizedBox(height: 8.h),
            TextField(
              controller: passwordController,
              obscureText: obscure,
              decoration: InputDecoration(
                hintText: "Password",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10.r),
                ),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12.w,
                  vertical: 10.h,
                ),
                suffixIcon: IconButton(
                  icon: Icon(
                    obscure ? Ionicons.eye_off_outline : Ionicons.eye_outline,
                    size: 18.sp,
                  ),
                  onPressed: () => setState(() => obscure = !obscure),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: isLoading ? null : () => Navigator.pop(ctx),
            child: const WidgetText(text: "Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: isLoading
                ? null
                : () async {
                    if (passwordController.text.trim().isEmpty) return;
                    setState(() => isLoading = true);
                    Navigator.pop(ctx);
                    await ref
                        .read(profileServiceProvider)
                        .scheduleAccountDeletion(
                          context,
                          ref,
                          password: passwordController.text.trim(),
                        );
                  },
            child: isLoading
                ? SizedBox(
                    width: 16.w,
                    height: 16.h,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const WidgetText(
                    text: "Schedule Deletion",
                    textColor: Colors.white,
                  ),
          ),
        ],
      ),
    ),
  );
}

// ── Cancel deletion dialog ────────────────────────────────────────────────────

void _showCancelDeletionDialog(
  BuildContext context,
  WidgetRef ref,
  int daysLeft,
) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
      title: Row(
        spacing: 8.w,
        children: [
          Icon(Ionicons.time_outline, color: Colors.orange, size: 20.sp),
          const WidgetText(
            text: "Deletion Scheduled",
            fontWeight: FontWeight.bold,
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WidgetText(
            text:
                "Your account is scheduled to be permanently deleted in $daysLeft day${daysLeft == 1 ? '' : 's'}.",
          ),
          SizedBox(height: 12.h),
          _infoBox("Cancelling will keep your account and all your data safe."),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const WidgetText(text: "Keep Scheduled"),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          onPressed: () {
            Navigator.pop(ctx);
            ref
                .read(profileServiceProvider)
                .cancelAccountDeletion(context, ref);
          },
          child: const WidgetText(
            text: "Cancel Deletion",
            textColor: Colors.white,
          ),
        ),
      ],
    ),
  );
}

// ── Shared helpers ────────────────────────────────────────────────────────────

Widget _warningBox(String text) {
  return Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppColors.red.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Ionicons.warning_outline, color: AppColors.red, size: 14),
        const SizedBox(width: 8),
        Expanded(
          child: WidgetText(text: text, fontSize: 11, textColor: AppColors.red),
        ),
      ],
    ),
  );
}

Widget _infoBox(String text) {
  return Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: Colors.blue.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Ionicons.information_circle_outline, color: Colors.blue, size: 14),
        const SizedBox(width: 8),
        Expanded(
          child: WidgetText(text: text, fontSize: 11, textColor: Colors.blue),
        ),
      ],
    ),
  );
}
