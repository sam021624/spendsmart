import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';

class NotificationsSettingsScreen extends ConsumerStatefulWidget {
  const NotificationsSettingsScreen({super.key});

  @override
  ConsumerState<NotificationsSettingsScreen> createState() =>
      _NotificationsSettingsScreenState();
}

class _NotificationsSettingsScreenState
    extends ConsumerState<NotificationsSettingsScreen> {
  // These should ideally be synced with SharedPreferences or Firestore
  bool _overspendingAlerts = true;
  bool _billReminders = true;
  bool _dailySummary = false;
  bool _aiInsights = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const WidgetText(
          text: "Notifications",
          fontWeight: FontWeight.bold,
        ),
        forceMaterialTransparency: true,
      ),
      body: ListView(
        padding: EdgeInsets.all(12.w),
        children: [
          _buildSectionHeader("Budget Alerts"),
          SizedBox(height: 8.h),
          _buildSwitchTile(
            title: "Overspending Alerts",
            subtitle: "Notify me when an envelope reaches 90% or is empty.",
            value: _overspendingAlerts,
            onChanged: (val) => setState(() => _overspendingAlerts = val),
            icon: Ionicons.alert_circle_outline,
          ),
          _buildSwitchTile(
            title: "Daily Summary",
            subtitle: "A quick recap of today's spending every evening.",
            value: _dailySummary,
            onChanged: (val) => setState(() => _dailySummary = val),
            icon: Ionicons.calendar_outline,
          ),
          SizedBox(height: 8.h),

          _buildSectionHeader("Bills & Goals"),
          SizedBox(height: 8.h),
          _buildSwitchTile(
            title: "Bill Reminders",
            subtitle: "Remind me 3 days before a bill is due.",
            value: _billReminders,
            onChanged: (val) => setState(() => _billReminders = val),
            icon: Ionicons.receipt_outline,
          ),
          _buildSwitchTile(
            title: "AI Insights",
            subtitle: "Smart suggestions from your AI Budget Coach.",
            value: _aiInsights,
            onChanged: (val) => setState(() => _aiInsights = val),
            icon: Ionicons.sparkles_outline,
          ),

          _buildPushNotificationStatus(),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return WidgetText(
      text: title,
      fontSize: 14.sp,
      fontWeight: FontWeight.bold,
    );
  }

  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required IconData icon,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: SwitchListTile(
        secondary: Icon(
          icon,
          color: Theme.of(context).colorScheme.onSurface,
          size: 22.sp,
        ),
        title: WidgetText(
          text: title,
          fontWeight: FontWeight.w600,
          fontSize: 14.sp,
        ),
        subtitle: WidgetText(
          text: subtitle,
          fontSize: 11.sp,
          textColor: Colors.grey,
        ),
        value: value,
        activeThumbColor: AppColors.white,
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildPushNotificationStatus() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Row(
        children: [
          const Icon(Ionicons.information_circle_outline, color: Colors.blue),
          SizedBox(width: 12.w),
          Expanded(
            child: WidgetText(
              text: "Push notifications are enabled on this device.",
              fontSize: 12.sp,
              textColor: Colors.blue.shade800,
            ),
          ),
        ],
      ),
    );
  }
}
