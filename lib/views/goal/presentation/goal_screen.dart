import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/goal_model.dart';
import 'package:spendsmart/services/goal_service.dart';
import 'package:spendsmart/views/goal/presentation/goal_detail_screen.dart';
import 'package:spendsmart/views/goal/widgets/goal_modals.dart';

class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({super.key});

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final Set<String> _completionWalletChecksInFlight = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final goalsAsync = ref.watch(goalsStreamProvider);

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(
          text: "Savings Goals",
          fontWeight: FontWeight.bold,
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          labelColor: AppColors.primary,
          unselectedLabelColor: Colors.grey,
          labelStyle: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600),
          unselectedLabelStyle: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.normal,
          ),
          tabs: const [
            Tab(text: 'Ongoing'),
            Tab(text: 'Completed'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCreateGoalModal(context, ref),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Ionicons.add),
        label: const Text('New goal'),
      ),
      body: goalsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text("Error: $err")),
        data: (goals) {
          _ensureCompletionWallets(goals);
          final pendingGoals = goals
              .where((g) => g.currentAmount < g.targetAmount)
              .toList();
          final completedGoals = goals
              .where((g) => g.currentAmount >= g.targetAmount)
              .toList();

          return TabBarView(
            controller: _tabController,
            children: [
              // Pending tab
              pendingGoals.isEmpty
                  ? _buildEmptyState(
                      icon: Ionicons.trophy_outline,
                      title: 'No ongoing goals',
                      subtitle:
                          'All your goals are complete! Create a new one to keep saving.',
                    )
                  : ListView(
                      padding: EdgeInsets.all(16.w),
                      children: pendingGoals
                          .map((goal) => _buildGoalCard(goal))
                          .toList(),
                    ),

              // Completed tab
              completedGoals.isEmpty
                  ? _buildEmptyState(
                      icon: Ionicons.checkmark_done_circle_outline,
                      title: 'No completed goals yet',
                      subtitle:
                          'Keep saving toward your goals. They\'ll appear here once reached.',
                    )
                  : ListView(
                      padding: EdgeInsets.all(16.w),
                      children: completedGoals
                          .map((goal) => _buildGoalCard(goal))
                          .toList(),
                    ),
            ],
          );
        },
      ),
    );
  }

  void _ensureCompletionWallets(List<GoalModel> goals) {
    final service = ref.read(goalServiceProvider);
    if (service == null) return;

    for (final goal in goals) {
      final needsCompletionWallet =
          goal.targetAmount > 0 &&
          goal.currentAmount >= goal.targetAmount &&
          goal.completedWalletId == null;
      if (!needsCompletionWallet ||
          !_completionWalletChecksInFlight.add(goal.id)) {
        continue;
      }

      service
          .ensureCompletedGoalWallet(goal.id)
          .then(
            (_) => _completionWalletChecksInFlight.remove(goal.id),
            onError: (_, __) => _completionWalletChecksInFlight.remove(goal.id),
          );
    }
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 80.sp, color: Colors.grey.shade400),
            SizedBox(height: 16.h),
            WidgetText(
              text: title,
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
            ),
            SizedBox(height: 8.h),
            WidgetText(
              text: subtitle,
              fontSize: 13.sp,
              textColor: Colors.grey,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGoalCard(GoalModel goal) {
    final progress = goal.targetAmount > 0
        ? goal.currentAmount / goal.targetAmount
        : 0.0;
    final percentage = (progress * 100).toInt();
    final goalColor = Color(goal.colorValue);
    final isComplete = percentage >= 100;

    return GestureDetector(
      onTap: () => context.navigateTo(GoalDetailScreen(goal: goal)),
      child: Container(
        margin: EdgeInsets.only(bottom: 16.h),
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: Colors.grey.withValues(alpha: 0.1)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    color: goalColor.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Ionicons.star, color: goalColor),
                ),
                SizedBox(width: 15.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      WidgetText(
                        text: goal.title,
                        fontWeight: FontWeight.bold,
                        fontSize: 16.sp,
                      ),
                      WidgetText(
                        text: goal.hasDeadline
                            ? "Target: ${goal.deadline}"
                            : "No target date",
                        textColor: Colors.grey,
                        fontSize: 12.sp,
                      ),
                    ],
                  ),
                ),
                WidgetText(
                  text: "$percentage%",
                  textColor: goalColor,
                  fontWeight: FontWeight.bold,
                ),
              ],
            ),
            SizedBox(height: 16.h),
            ClipRRect(
              borderRadius: BorderRadius.circular(5.r),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                backgroundColor: Colors.grey.withValues(alpha: 0.1),
                valueColor: AlwaysStoppedAnimation<Color>(goalColor),
                minHeight: 10.h,
              ),
            ),
            SizedBox(height: 12.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                WidgetText(
                  text: formatPeso(goal.currentAmount),
                  fontWeight: FontWeight.bold,
                  fontSize: 14.sp,
                ),
                WidgetText(
                  text: formatPeso(goal.targetAmount),
                  textColor: Colors.grey,
                  fontSize: 14.sp,
                ),
              ],
            ),
            SizedBox(height: 12.h),
            if (!isComplete)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () =>
                      showContributeToGoalModal(context, ref, goal),
                  icon: const Icon(Ionicons.add, size: 18),
                  label: const Text('Add savings'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    padding: EdgeInsets.symmetric(vertical: 12.h),
                  ),
                ),
              )
            else
              Container(
                padding: EdgeInsets.symmetric(vertical: 10.h),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Ionicons.checkmark_circle,
                      color: Colors.green,
                      size: 16.sp,
                    ),
                    SizedBox(width: 6.w),
                    WidgetText(
                      text: "Goal Reached!",
                      textColor: Colors.green,
                      fontWeight: FontWeight.bold,
                      fontSize: 13.sp,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
