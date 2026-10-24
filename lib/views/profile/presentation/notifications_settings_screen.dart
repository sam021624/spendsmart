import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';

final _notifPrefsProvider = StreamProvider<Map<String, dynamic>>((ref) {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return Stream.value({});
  return FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection('settings')
      .doc('notifications')
      .snapshots()
      .map((snap) => snap.data() ?? {});
});

class NotificationsSettingsScreen extends ConsumerWidget {
  const NotificationsSettingsScreen({super.key});

  Future<void> _toggle(String key, bool value) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('settings')
        .doc('notifications')
        .set({key: value}, SetOptions(merge: true));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefsAsync = ref.watch(_notifPrefsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const WidgetText(
          text: "Notifications",
          fontWeight: FontWeight.bold,
        ),
        forceMaterialTransparency: true,
      ),
      body: prefsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) =>
            const Center(child: WidgetText(text: "Failed to load settings.")),
        data: (prefs) => ListView(
          padding: EdgeInsets.all(12.w),
          children: [
            _buildSectionHeader("General"),
            SizedBox(height: 8.h),
            _buildSwitchTile(
              context,
              title: "Push Notifications",
              subtitle: "Receive all push notifications from SpendSmart.",
              value: prefs['pushEnabled'] ?? true,
              onChanged: (val) => _toggle('pushEnabled', val),
              icon: Ionicons.notifications_outline,
            ),
            SizedBox(height: 8.h),
            _buildSectionHeader("Budget Alerts"),
            SizedBox(height: 8.h),
            _buildSwitchTile(
              context,
              title: "Overspending Alerts",
              subtitle: "Notify me when an envelope reaches 90% or is empty.",
              value: prefs['overspendingAlerts'] ?? true,
              onChanged: (val) => _toggle('overspendingAlerts', val),
              icon: Ionicons.alert_circle_outline,
            ),
            SizedBox(height: 8.h),
            _buildSectionHeader("Bills"),
            SizedBox(height: 8.h),
            _buildSwitchTile(
              context,
              title: "Bill Reminders",
              subtitle: "Remind me 1 day before a bill is due.",
              value: prefs['billReminders'] ?? true,
              onChanged: (val) => _toggle('billReminders', val),
              icon: Ionicons.receipt_outline,
            ),
            SizedBox(height: 8.h),
            _buildSectionHeader("Spending Habits"),
            SizedBox(height: 8.h),
            _buildSwitchTile(
              context,
              title: "Daily Expense Reminder",
              subtitle:
                  "Remind me at 8 PM to log my expenses if I haven't tracked anything yet.",
              value: prefs['expenseReminders'] ?? true,
              onChanged: (val) => _toggle('expenseReminders', val),
              icon: Ionicons.pencil_outline,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Builder(
      builder: (context) =>
          WidgetText(text: title, fontSize: 14.sp, fontWeight: FontWeight.bold),
    );
  }

  Widget _buildSwitchTile(
    BuildContext context, {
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
}
