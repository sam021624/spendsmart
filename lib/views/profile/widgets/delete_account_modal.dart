import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/providers/profile_provider.dart';

/// Shows a confirmation dialog for account deletion.
/// For email/password users, prompts for password re-authentication.
/// For Google users, triggers Google re-auth automatically.
void showDeleteAccountModal(BuildContext context, WidgetRef ref) {
  final firebaseUser = FirebaseAuth.instance.currentUser;
  if (firebaseUser == null) return;

  final isGoogleUser = firebaseUser.providerData.any(
    (p) => p.providerId == 'google.com',
  );

  if (isGoogleUser) {
    _showGoogleDeleteConfirmation(context, ref);
  } else {
    _showPasswordDeleteConfirmation(context, ref);
  }
}

void _showGoogleDeleteConfirmation(BuildContext context, WidgetRef ref) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
      title: Row(
        spacing: 8.w,
        children: [
          Icon(Ionicons.warning_outline, color: AppColors.red, size: 20.sp),
          const WidgetText(text: "Delete Account", fontWeight: FontWeight.bold),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const WidgetText(
            text:
                "This will permanently delete your account and all associated data. This action cannot be undone.",
          ),
          SizedBox(height: 12.h),
          Container(
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(
              color: AppColors.red.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Row(
              spacing: 8.w,
              children: [
                Icon(
                  Ionicons.information_circle_outline,
                  color: AppColors.red,
                  size: 16.sp,
                ),
                Expanded(
                  child: WidgetText(
                    text:
                        "You'll be asked to sign in with Google to confirm your identity.",
                    fontSize: 11.sp,
                    textColor: AppColors.red,
                  ),
                ),
              ],
            ),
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
            ref.read(profileServiceProvider).deleteAccount(context, ref);
          },
          child: const WidgetText(
            text: "Delete My Account",
            textColor: Colors.white,
          ),
        ),
      ],
    ),
  );
}

void _showPasswordDeleteConfirmation(BuildContext context, WidgetRef ref) {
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
            Icon(Ionicons.warning_outline, color: AppColors.red, size: 20.sp),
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
                  "This will permanently delete your account and all associated data. This action cannot be undone.",
            ),
            SizedBox(height: 16.h),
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
                        .deleteAccount(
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
                    text: "Delete My Account",
                    textColor: Colors.white,
                  ),
          ),
        ],
      ),
    ),
  );
}
