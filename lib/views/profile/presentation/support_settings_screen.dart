import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/views/profile/presentation/contact_support_screen.dart';

class SupportSettingsScreen extends ConsumerWidget {
  const SupportSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const WidgetText(text: "Support", fontWeight: FontWeight.bold),
        forceMaterialTransparency: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(12.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                spacing: 8.h,
                children: [
                  _buildSupportHeader(),
                  _buildSupportTile(
                    icon: Ionicons.chatbubble_ellipses_outline,
                    title: "Live Chat",
                    subtitle: "Average response time: 5 mins",
                    onTap: () {},
                  ),
                  _buildSupportTile(
                    icon: Ionicons.mail_outline,
                    title: "Email Support",
                    subtitle: "Send us a message",
                    onTap: () => context.navigateTo(const ContactSupportScreen()),
                  ),
                  _buildSupportTile(
                    icon: Ionicons.book_outline,
                    title: "FAQ & Help Center",
                    subtitle: "Common questions and guides",
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
          _buildBottomContent(), // Now properly placed at the bottom
        ],
      ),
    );
  }

  Widget _buildSupportHeader() {
    return Column(
      spacing: 8.h,
      children: [
        Container(
          padding: EdgeInsets.all(20.w),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Ionicons.headset_outline,
            size: 50.sp,
            color: AppColors.primary,
          ),
        ),
        const WidgetText(
          text: "How can we help you?",
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        const WidgetText(
          text: "Our team is here to help you manage your budget better.",
          textAlign: TextAlign.center,
          textColor: Colors.grey,
        ),
      ],
    );
  }

  Widget _buildSupportTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Builder(
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: ListTile(
          onTap: onTap,
          leading: Icon(icon, color: AppColors.primary),
          title: WidgetText(
            text: title,
            fontWeight: FontWeight.bold,
            fontSize: 14.sp,
          ),
          subtitle: WidgetText(
            text: subtitle,
            fontSize: 11.sp,
            textColor: Colors.grey,
          ),
          trailing: Icon(
            Icons.chevron_right,
            size: 18,
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.4),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomContent() {
    return Padding(
      padding: EdgeInsetsGeometry.symmetric(horizontal: 12.w),
      child: Column(
        spacing: 8.h,
        children: [
          const WidgetText(
            text: "Need urgent help?",
            fontWeight: FontWeight.bold,
          ),
          WidgetButton(
            text: "Call Support",
            color: Colors.white,
            textColor: AppColors.primary,
            onPressed: () {},
          ),
          SizedBox(height: 16.h),
        ],
      ),
    );
  }
}
