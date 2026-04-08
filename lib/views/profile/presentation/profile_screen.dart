import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/helper/date_formatter.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/services/image_service.dart';
import 'package:spendsmart/views/checkout/presentation/checkout_screen.dart';
import 'package:spendsmart/views/onboarding/onboarding_screen.dart';
import 'package:spendsmart/views/profile/presentation/appearance_settings_screen.dart';
import 'package:spendsmart/views/profile/presentation/notifications_settings_screen.dart';
import 'package:spendsmart/views/profile/presentation/security_settings_screen.dart';
import 'package:spendsmart/views/profile/presentation/support_settings_screen.dart';
import 'package:spendsmart/views/profile/widgets/reset_modal.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isUploadingImage = false;

  Future<void> _handleGoPremium(BuildContext context) async {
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
                price: "PHP 99 / month",
                plan: "monthly",
              ),
              SizedBox(height: 8.h),
              _buildPlanTile(
                context,
                title: "Annual",
                price: "PHP 999 / year  •  Save 16%",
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
      final callable = FirebaseFunctions.instance.httpsCallable(
        'createCheckout',
      );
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
            color: highlight
                ? Colors.amber
                : Colors.grey.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            WidgetText(
              text: title,
              fontWeight: FontWeight.bold,
              fontSize: 14.sp,
            ),
            WidgetText(
              text: price,
              fontSize: 13.sp,
              textColor: highlight
                  ? Colors.amber.shade700
                  : Colors.grey.shade700,
            ),
          ],
        ),
      ),
    );
  }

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
    final envelopesAsync = ref.watch(envelopesStreamProvider);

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
              const Align(
                alignment: Alignment.centerLeft,
                child: WidgetText(
                  text: "Income & Funding",
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              userAsync.when(
                data: (user) {
                  final totalIncome = user?.monthlyIncome ?? 0.0;
                  return envelopesAsync.when(
                    data: (envelopes) {
                      final allocated = envelopes.fold(
                        0.0,
                        (a, e) => a + e.budgetAmount,
                      );
                      return _buildFundingCard(
                        context,
                        totalIncome - allocated,
                        totalIncome,
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => Text("Error: $e"),
                  );
                },
                loading: () => const SizedBox(),
                error: (e, _) => const SizedBox(),
              ),
              SizedBox(height: 4.h),
              const Align(
                alignment: Alignment.topLeft,
                child: WidgetText(
                  text: "Preferences",
                  fontWeight: FontWeight.bold,
                ),
              ),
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

    return Column(
      spacing: 8.h,
      children: [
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
        _buildSettingsTile(
          icon: Ionicons.help_circle_outline,
          title: "Support",
          subtitle: "Chat with us",
          onTap: () => context.navigateTo(const SupportSettingsScreen()),
        ),
        _buildSettingsTile(
          icon: isPremium ? Ionicons.star : Ionicons.star_outline,
          iconColor: Colors.amber,
          title: isPremium ? "Premium Active" : "Go Premium",
          titleColor: Colors.amber,
          subtitle: expiryText,
          onTap: isPremium ? null : () => _handleGoPremium(context),
        ),
        _buildSettingsTile(
          icon: Ionicons.refresh_outline,
          iconColor: Colors.orange,
          title: "Reset Progress",
          titleColor: Colors.orange,
          subtitle: "Clear all data and start over",
          onTap: () => showResetConfirmation(context, ref),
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
          ],
        ),
        WidgetText(text: email, textColor: Colors.grey, fontSize: 12.sp),
      ],
    );
  }

  Widget _buildFundingCard(
    BuildContext context,
    double readyAmount,
    double totalIncome,
  ) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const WidgetText(text: "Ready to Assign"),
              WidgetText(
                text: "${formatPeso(readyAmount)}",
                fontWeight: FontWeight.bold,
                fontSize: 16.sp,
                textColor: readyAmount < 0 ? Colors.red : AppColors.primary,
              ),
            ],
          ),
          SizedBox(height: 8.h),
          WidgetButton(
            text: "Deposit Income",
            onPressed: () => _showDepositModal(context, totalIncome),
          ),
        ],
      ),
    );
  }

  void _showDepositModal(BuildContext context, double currentIncome) {
    final controller = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
          left: 20.w,
          right: 20.w,
          top: 20.h,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const WidgetText(
              text: "Add Monthly Income",
              fontWeight: FontWeight.bold,
            ),
            SizedBox(height: 10.h),
            WidgetTextField(
              controller: controller,
              hintText: "Enter amount (e.g. 5000)",
              keyboardType: TextInputType.number,
              iconData: Ionicons.cash_outline,
            ),
            SizedBox(height: 20.h),
            WidgetButton(
              text: "Add to Funds",
              onPressed: () async {
                final amount = double.tryParse(controller.text) ?? 0;
                final uid = FirebaseAuth.instance.currentUser?.uid;
                if (uid != null && amount > 0) {
                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(uid)
                      .update({'monthlyIncome': currentIncome + amount});
                  if (context.mounted) Navigator.pop(context);
                }
              },
            ),
          ],
        ),
      ),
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
    return ListTile(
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
    );
  }
}
