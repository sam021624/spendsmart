import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/helper/date_formatter.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/services/image_service.dart';
import 'package:spendsmart/views/auth/sign_up/widgets/terms_and_agreements.dart';
import 'package:spendsmart/views/envelope/widgets/subscription_modal.dart';
import 'package:spendsmart/views/onboarding/onboarding_screen.dart';
import 'package:spendsmart/views/profile/presentation/activity_log_screen.dart';
import 'package:spendsmart/views/profile/presentation/edit_profile_screen.dart';
import 'package:spendsmart/views/profile/presentation/guides_screen.dart';
import 'package:spendsmart/views/profile/presentation/appearance_settings_screen.dart';
import 'package:spendsmart/views/profile/presentation/notifications_settings_screen.dart';
import 'package:spendsmart/views/profile/presentation/payment_history_screen.dart';
import 'package:spendsmart/views/profile/presentation/security_settings_screen.dart';
import 'package:spendsmart/views/profile/presentation/contact_support_screen.dart';
import 'package:spendsmart/views/profile/presentation/faq_screen.dart';
import 'package:spendsmart/views/profile/presentation/review_screen.dart';
import 'package:spendsmart/views/profile/widgets/delete_account_modal.dart';
import 'package:spendsmart/views/profile/widgets/reset_modal.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isUploadingImage = false;

  Future<void> _handleLogout(BuildContext context, WidgetRef ref) async {
    try {
      await FirebaseAuth.instance.signOut();
      if (context.mounted) {
        context.pushAndClear(const OnboardingScreen());
        WidgetSnackbar.showSuccess(
          context: context,
          title: "Logged Out",
          message: "See you soon!",
        );
      }
    } catch (e) {
      if (context.mounted) {
        WidgetSnackbar.showError(context: context, message: "Logout failed.");
      }
    }
  }

  Future<void> _handleChangeProfilePicture() async {
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const WidgetText(
                text: "Change Profile Picture",
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 8.h),
              ListTile(
                leading: const Icon(
                  Ionicons.camera_outline,
                  color: AppColors.primary,
                ),
                title: const WidgetText(text: "Take Photo"),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(
                  Ionicons.image_outline,
                  color: AppColors.primary,
                ),
                title: const WidgetText(text: "Choose from Gallery"),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;
    setState(() => _isUploadingImage = true);

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final imageService = ref.read(imageServiceProvider);
      final File? imageFile = await imageService.pickImage(source);
      if (imageFile != null) {
        final url = await imageService.uploadAndSyncProfilePicture(
          uid: uid,
          imageFile: imageFile,
        );
        if (mounted && url != null) {
          WidgetSnackbar.showSuccess(
            context: context,
            message: "Profile updated!",
          );
        }
      }
    }
    if (mounted) setState(() => _isUploadingImage = false);
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(userDataProvider);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(16.w),
          child: Column(
            spacing: 8.h,
            children: [
              userAsync.when(
                data: (user) => _buildUserHeader(
                  name: user?.username ?? "User",
                  email: user?.email ?? "No Email Provided",
                  imageUrl: user?.profilePicture,
                  isPremium: user?.isPremium ?? false,
                ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) =>
                    _buildUserHeader(name: "Error", email: "Try again later"),
              ),

              SizedBox(height: 4.h),
              _buildPreferencesTab(
                context,
                ref,
                userAsync.value?.isPremium ?? false,
              ),
              SizedBox(height: 24.h),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreferencesTab(
    BuildContext context,
    WidgetRef ref,
    bool isPremium,
  ) {
    final user = ref.watch(userDataProvider).value;
    final expiry = user?.subscriptionExpiry;
    final expiryText = expiry != null
        ? "Active until ${formatDate(expiry)}"
        : "Unlock all features";

    final isDeletionScheduled = user?.isDeletionScheduled ?? false;
    final deletionDaysLeft = user?.deletionDaysLeft ?? 0;
    final isTrialActive = user?.isTrialActive ?? false;
    final trialDaysLeft = user?.trialDaysLeft ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Deletion scheduled warning banner
        if (isDeletionScheduled)
          GestureDetector(
            onTap: () => showDeleteAccountModal(
              context,
              ref,
              isDeletionScheduled: true,
              deletionDaysLeft: deletionDaysLeft,
            ),
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10.r),
                border: Border.all(color: Colors.orange.withValues(alpha: 0.4)),
              ),
              child: Row(
                spacing: 10.w,
                children: [
                  Icon(
                    Ionicons.warning_outline,
                    color: Colors.orange,
                    size: 18.sp,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        WidgetText(
                          text:
                              "Account deletion in $deletionDaysLeft day${deletionDaysLeft == 1 ? '' : 's'}",
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                          textColor: Colors.orange,
                        ),
                        WidgetText(
                          text: "Tap to cancel deletion",
                          fontSize: 10.sp,
                          textColor: Colors.orange,
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: Colors.orange, size: 18.sp),
                ],
              ),
            ),
          ),

        if (isDeletionScheduled) SizedBox(height: 12.h),

        // --- Preferences Section ---
        _buildSectionHeader("Preferences"),
        _buildSettingsTile(
          icon: Ionicons.notifications_outline,
          title: "Notifications",
          subtitle: "Alerts for overspending",
          onTap: () => context.navigateTo(const NotificationsSettingsScreen()),
        ),
        _buildSettingsTile(
          icon: Ionicons.shield_checkmark_outline,
          title: "Security",
          subtitle: "Change Password",
          onTap: () => context.navigateTo(const SecuritySettingsScreen()),
        ),
        _buildSettingsTile(
          icon: Ionicons.color_palette_outline,
          title: "Appearance",
          subtitle: "Dark Mode & Themes",
          onTap: () => context.navigateTo(const AppearanceSettingsScreen()),
        ),

        SizedBox(height: 20.h),

        // --- Subscription Section ---
        _buildSectionHeader("Subscription"),
        _buildSettingsTile(
          icon: isPremium ? Ionicons.star : Ionicons.star_outline,
          iconColor: Colors.amber,
          title: isPremium ? "Premium Active" : "Go Premium",
          titleColor: Colors.amber,
          subtitle: isPremium
              ? expiryText
              : isTrialActive
              ? "Trial ends in $trialDaysLeft day${trialDaysLeft == 1 ? '' : 's'} — Upgrade now"
              : "Unlock all features",
          onTap: isPremium ? null : () => handleGoPremium(context),
        ),
        _buildSettingsTile(
          icon: Ionicons.receipt_outline,
          title: "Payment History",
          subtitle: "View your subscription transactions",
          onTap: () => context.navigateTo(const PaymentHistoryScreen()),
        ),

        SizedBox(height: 20.h),

        // --- More Info & Support Section ---
        _buildSectionHeader("More Info & Support"),
        _buildSettingsTile(
          icon: Ionicons.book_outline,
          title: "Guides",
          subtitle: "Tips and tutorials for budgeting",
          onTap: () => context.navigateTo(const GuidesScreen()),
        ),
        _buildSettingsTile(
          icon: Ionicons.help_buoy_outline,
          title: "FAQs",
          subtitle: "Answers to common questions",
          onTap: () => context.navigateTo(const FaqScreen()),
        ),
        _buildSettingsTile(
          icon: Ionicons.help_circle_outline,
          title: "Support",
          subtitle: "Chat with us",
          onTap: () => context.navigateTo(const ContactSupportScreen()),
        ),
        _buildSettingsTile(
          icon: Ionicons.star_outline,
          iconColor: Colors.amber,
          title: "Rate SpendSmart",
          subtitle: "Share your experience with us",
          onTap: () => context.navigateTo(const ReviewScreen()),
        ),
        _buildSettingsTile(
          icon: Ionicons.time_outline,
          title: "Activity Log",
          subtitle: "View your recent actions",
          onTap: () => context.navigateTo(const ActivityLogScreen()),
        ),
        _buildSettingsTile(
          icon: Ionicons.document_text_outline,
          title: "Terms & Conditions",
          subtitle: "Terms of Service and Privacy Policy",
          onTap: () => showTermsAndConditionsModal(context),
        ),

        SizedBox(height: 20.h),

        // --- Danger Zone Section ---
        _buildSectionHeader("Account"),
        _buildSettingsTile(
          icon: Ionicons.refresh_outline,
          iconColor: Colors.orange,
          title: "Reset Progress",
          titleColor: Colors.orange,
          subtitle: "Clear all data and start over",
          onTap: () => showResetConfirmation(context, ref),
        ),
        _buildSettingsTile(
          icon: isDeletionScheduled
              ? Ionicons.close_circle_outline
              : Ionicons.trash_outline,
          iconColor: AppColors.red,
          title: isDeletionScheduled
              ? "Cancel Account Deletion"
              : "Delete Account",
          titleColor: AppColors.red,
          subtitle: isDeletionScheduled
              ? "Deletion in $deletionDaysLeft day${deletionDaysLeft == 1 ? '' : 's'} — tap to cancel"
              : "Schedule permanent account removal",
          onTap: () => showDeleteAccountModal(
            context,
            ref,
            isDeletionScheduled: isDeletionScheduled,
            deletionDaysLeft: deletionDaysLeft,
          ),
        ),
        _buildSettingsTile(
          icon: Ionicons.exit_outline,
          iconColor: AppColors.red,
          title: "Logout",
          titleColor: AppColors.red,
          subtitle: "Sign out of your account",
          onTap: () => _showLogoutDialog(context, ref),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: EdgeInsets.only(bottom: 4.h),
      child: WidgetText(
        text: title,
        fontSize: 14.sp,
        fontWeight: FontWeight.bold,
        textColor: Colors.grey,
      ),
    );
  }

  Widget _buildUserHeader({
    required String name,
    required String email,
    String? imageUrl,
    bool isPremium = false,
  }) {
    return Column(
      children: [
        GestureDetector(
          onTap: _isUploadingImage ? null : _handleChangeProfilePicture,
          child: Stack(
            alignment: Alignment.bottomRight,
            children: [
              CircleAvatar(
                radius: 40.r,
                backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                backgroundImage: (imageUrl != null && imageUrl.isNotEmpty)
                    ? NetworkImage(imageUrl)
                    : null,
                child: _isUploadingImage
                    ? const CircularProgressIndicator(strokeWidth: 2)
                    : (imageUrl == null || imageUrl.isEmpty)
                    ? Icon(Icons.person, size: 50.sp, color: AppColors.primary)
                    : null,
              ),
              if (!_isUploadingImage)
                CircleAvatar(
                  radius: 12.r,
                  backgroundColor: AppColors.primary,
                  child: Icon(
                    Ionicons.camera,
                    size: 14.sp,
                    color: Colors.white,
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: 8.h),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6.w,
          children: [
            WidgetText(
              text: name,
              fontSize: 20.sp,
              fontWeight: FontWeight.bold,
            ),
            if (isPremium)
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Colors.amber, Colors.orange],
                  ),
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 3.w,
                  children: [
                    Icon(Ionicons.star, size: 10.sp, color: Colors.white),
                    WidgetText(
                      text: "Premium",
                      fontSize: 10.sp,
                      textColor: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ],
                ),
              ),
            GestureDetector(
              onTap: () => context.navigateTo(const EditProfileScreen()),
              child: Icon(
                Ionicons.pencil_outline,
                size: 16.sp,
                color: Colors.grey,
              ),
            ),
          ],
        ),
        WidgetText(text: email, textColor: Colors.grey, fontSize: 12.sp),
      ],
    );
  }

  void _showLogoutDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const WidgetText(text: "Logout", fontWeight: FontWeight.bold),
        content: const WidgetText(text: "Are you sure you want to log out?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: WidgetText(text: "Cancel", fontSize: 12.sp),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _handleLogout(context, ref);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.red),
            child: WidgetText(
              text: "Yes",
              textColor: AppColors.white,
              fontSize: 12.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    Color? iconColor,
    required String title,
    Color? titleColor,
    required String subtitle,
    VoidCallback? onTap,
  }) {
    final defaultColor = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: ListTile(
        leading: Icon(icon, color: iconColor ?? defaultColor),
        title: WidgetText(
          text: title,
          fontSize: 12.sp,
          fontWeight: FontWeight.bold,
          textColor: titleColor ?? defaultColor,
        ),
        subtitle: WidgetText(text: subtitle, fontSize: 10.sp),
        trailing: const Icon(Icons.chevron_right, size: 20),
        onTap: onTap,
      ),
    );
  }
}
