import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/services/goal_service.dart';
import 'package:spendsmart/views/goal/presentation/goal_screen.dart';
import 'package:spendsmart/views/plan/presentation/plan_bills_screen.dart';
import 'package:spendsmart/views/recurring_expenses/recurring_expenses_screen.dart';

class PlanScreen extends ConsumerWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalsAsync = ref.watch(goalsStreamProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
          children: [
            // Header
            WidgetText(
              text: 'Plan',
              fontSize: 28.sp,
              fontWeight: FontWeight.bold,
            ),
            SizedBox(height: 4.h),
            WidgetText(
              text: 'Manage your budgets, goals, and more.',
              fontSize: 14.sp,
              textColor: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            SizedBox(height: 24.h),

            // Personal goals
            _buildPlanTile(
              context,
              icon: Ionicons.flag_outline,
              title: 'Personal goals',
              subtitle: goalsAsync.when(
                data: (goals) {
                  final ongoing = goals
                      .where((g) => g.currentAmount < g.targetAmount)
                      .length;
                  return 'Track savings goals and milestones${ongoing > 0 ? ' • $ongoing ongoing' : ''}';
                },
                loading: () => 'Loading...',
                error: (_, __) => 'Track savings goals and milestones',
              ),
              onTap: () => context.navigateTo(const GoalsScreen()),
              isDark: isDark,
            ),
            SizedBox(height: 12.h),

            // Bill envelopes
            _buildPlanTile(
              context,
              icon: Ionicons.receipt_outline,
              title: 'Bill envelopes',
              subtitle: 'Set aside money for bills and mark them paid',
              onTap: () => context.navigateTo(const PlanBillsScreen()),
              isDark: isDark,
            ),
            SizedBox(height: 12.h),

            // Recurring expenses
            _buildPlanTile(
              context,
              icon: Ionicons.calendar_outline,
              title: 'Recurring expenses',
              subtitle: 'Schedule recurring bills and subscriptions',
              onTap: () => context.navigateTo(const RecurringExpensesScreen()),
              isDark: isDark,
            ),
            SizedBox(height: 24.h),
          ],
        ),
      ),
    );
  }

  Widget _buildPlanTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    final colorScheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF1E1E1E)
              : colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16.r),
          border: isDark ? null : Border.all(color: colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            Icon(icon, size: 22.sp, color: colorScheme.primary),
            SizedBox(width: 14.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WidgetText(
                    text: title,
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                  ),
                  SizedBox(height: 2.h),
                  WidgetText(
                    text: subtitle,
                    fontSize: 12.sp,
                    textColor: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
            Icon(
              Ionicons.chevron_forward,
              size: 18.sp,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
