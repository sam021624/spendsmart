import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_formatter.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/models/goal_model.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/providers/wallet_provider.dart';
import 'package:spendsmart/services/goal_service.dart';
import 'package:spendsmart/views/goal/widgets/goal_modals.dart';

class GoalDetailScreen extends ConsumerWidget {
  final GoalModel goal;

  const GoalDetailScreen({super.key, required this.goal});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch the live goal so the UI reflects mutations (emergency release,
    // contributions) without requiring a screen pop and re-push.
    final liveGoal = ref.watch(goalByIdProvider(goal.id)) ?? goal;
    final goalService = ref.watch(goalServiceProvider);
    final goalColor = Color(liveGoal.colorValue);
    final progress = liveGoal.targetAmount > 0
        ? liveGoal.currentAmount / liveGoal.targetAmount
        : 0.0;
    final percentage = (progress * 100).toInt();
    final isComplete =
        (liveGoal.targetAmount > 0 && liveGoal.currentAmount >= liveGoal.targetAmount) ||
        (liveGoal.completedWalletId?.trim().isNotEmpty ?? false);
    final canReleaseEmergencyFunds = !isComplete && liveGoal.currentAmount >= 0.01;

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: WidgetText(text: goal.title, fontWeight: FontWeight.bold),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'edit') {
                showEditGoalModal(context, ref, goal);
              } else if (value == 'delete') {
                _confirmDeleteGoal(context, ref);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Ionicons.create_outline, size: 18),
                    SizedBox(width: 8),
                    Text('Edit Goal'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Ionicons.trash_outline, color: Colors.red, size: 18),
                    SizedBox(width: 8),
                    Text('Delete', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: !isComplete
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (canReleaseEmergencyFunds) ...[
                  FloatingActionButton.extended(
                    heroTag: 'emergency-release-${liveGoal.id}',
                    onPressed: () => _showEmergencyReleaseSheet(context, ref, liveGoal),
                    backgroundColor: Colors.deepOrange,
                    foregroundColor: Colors.white,
                    icon: const Icon(Ionicons.arrow_down, size: 18),
                    label: const Text('Emergency Release'),
                  ),
                  SizedBox(height: 12.h),
                ],
                FloatingActionButton.extended(
                  heroTag: 'add-savings-${liveGoal.id}',
                  onPressed: () =>
                      showContributeToGoalModal(context, ref, liveGoal),
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  icon: const Icon(Ionicons.add, size: 18),
                  label: const Text('Add Savings'),
                ),
              ],
            )
          : null,
      body: goalService == null
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(20.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Progress card
                        _buildProgressCard(context, liveGoal, goalColor, percentage, progress),
                        SizedBox(height: 24.h),
                        const WidgetText(
                          text: "Contribution History",
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        SizedBox(height: 8.h),
                      ],
                    ),
                  ),
                ),
                // Contribution list
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 100.h),
                  sliver: _buildContributionList(goalService, liveGoal, goalColor, ref),
                ),
              ],
            ),
    );
  }

  Widget _buildProgressCard(
    BuildContext context,
    GoalModel liveGoal,
    Color goalColor,
    int percentage,
    double progress,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.black,
        borderRadius: BorderRadius.circular(24.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(10.w),
                decoration: BoxDecoration(
                  color: goalColor.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  IconData(liveGoal.iconCode, fontFamily: 'MaterialIcons'),
                  color: goalColor,
                  size: 22.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WidgetText(
                      text: liveGoal.title,
                      textColor: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16.sp,
                    ),
                    if (liveGoal.hasDeadline)
                      WidgetText(
                        text: 'Target: ${liveGoal.deadline}',
                        textColor: Colors.white70,
                        fontSize: 12.sp,
                      ),
                  ],
                ),
              ),
              WidgetText(
                text: '$percentage%',
                textColor: goalColor,
                fontWeight: FontWeight.bold,
                fontSize: 18.sp,
              ),
            ],
          ),
          SizedBox(height: 20.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(6.r),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              valueColor: AlwaysStoppedAnimation<Color>(goalColor),
              minHeight: 8.h,
            ),
          ),
          SizedBox(height: 12.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              WidgetText(
                text: formatPeso(liveGoal.currentAmount),
                textColor: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14.sp,
              ),
              WidgetText(
                text: formatPeso(liveGoal.targetAmount),
                textColor: Colors.white70,
                fontSize: 14.sp,
              ),
            ],
          ),
          SizedBox(height: 4.h),
          WidgetText(
            text:
                '${formatPeso(liveGoal.targetAmount - liveGoal.currentAmount)} remaining',
            textColor: Colors.white54,
            fontSize: 12.sp,
          ),
        ],
      ),
    );
  }

  Widget _buildContributionList(
    GoalService goalService,
    GoalModel liveGoal,
    Color goalColor,
    WidgetRef ref,
  ) {
    final isComplete =
        (liveGoal.targetAmount > 0 && liveGoal.currentAmount >= liveGoal.targetAmount) ||
        (liveGoal.completedWalletId?.trim().isNotEmpty ?? false);

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: goalService.getContributions(liveGoal.id),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SliverToBoxAdapter(
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final contributions = snapshot.data ?? [];

        if (contributions.isEmpty) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 40.h),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Ionicons.wallet_outline,
                      size: 48.sp,
                      color: Colors.grey.shade400,
                    ),
                    SizedBox(height: 8.h),
                    WidgetText(
                      text: 'No contributions yet',
                      fontSize: 13.sp,
                      textColor: Colors.grey,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return SliverList(
          delegate: SliverChildBuilderDelegate((context, index) {
            final contribution = contributions[index];
            final amount = (contribution['amount'] as num?)?.toDouble() ?? 0.0;
            final isEmergencyRelease =
                contribution['type'] == 'emergency_release';
            final walletName = isEmergencyRelease
                ? contribution['destinationWalletName'] as String? ?? 'Unknown'
                : contribution['walletName'] as String? ?? 'Unknown';
            final contributionId = contribution['id'] as String? ?? '';
            final date = (contribution['date'] as Timestamp?)?.toDate();
            final dateStr = date != null
                ? DateFormat('MMM d, yyyy • h:mm a').format(date)
                : '';
            final amountColor = isEmergencyRelease ? Colors.red : Colors.green;

            return Padding(
              padding: EdgeInsets.only(bottom: 8.h),
              child: ListTile(
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12.w,
                  vertical: 4.h,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
                tileColor: Theme.of(context).cardColor,
                leading: CircleAvatar(
                  backgroundColor: (isEmergencyRelease ? Colors.red : goalColor)
                      .withValues(alpha: 0.1),
                  child: Icon(
                    isEmergencyRelease
                        ? Ionicons.arrow_down
                        : Ionicons.arrow_up,
                    color: isEmergencyRelease ? Colors.red : goalColor,
                    size: 20,
                  ),
                ),
                title: WidgetText(
                  text:
                      '${isEmergencyRelease ? '-' : '+'} ${formatPeso(amount)}',
                  fontWeight: FontWeight.w600,
                  textColor: amountColor,
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WidgetText(
                      text:
                          '${isEmergencyRelease ? 'To' : 'From'}: $walletName',
                      fontSize: 12.sp,
                      textColor: Colors.grey,
                    ),
                    if (dateStr.isNotEmpty)
                      WidgetText(
                        text: dateStr,
                        fontSize: 11.sp,
                        textColor: Colors.grey.shade500,
                      ),
                  ],
                ),
                onTap: () => _showContributionOptions(
                  context,
                  ref,
                  contributionId: contributionId,
                  amount: amount,
                  walletName: walletName,
                  dateStr: dateStr,
                  isEmergencyRelease: isEmergencyRelease,
                  isComplete: isComplete,
                ),
              ),
            );
          }, childCount: contributions.length),
        );
      },
    );
  }


  void _confirmDeleteGoal(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Goal'),
        content: Text(
          'Delete "${goal.title}"? This will remove the goal and refund all contributions back to their wallets. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final goalService = ref.read(goalServiceProvider);
    if (goalService == null) return;

    try {
      await goalService.deleteGoal(goal.id);
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Goal deleted and contributions refunded'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to delete: $e')));
      }
    }
  }

  void _showEmergencyReleaseSheet(BuildContext context, WidgetRef ref, GoalModel liveGoal) {
    final amountController = TextEditingController();
    WalletModel? selectedWallet;
    final parentContext = context;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
      ),
      builder: (sheetContext) {
        final walletsAsync = ref.watch(walletsStreamProvider);

        return StatefulBuilder(
          builder: (context, setModalState) {
            final amount = CurrencyInputFormatter.parse(amountController.text);
            final eligibleWallets = (walletsAsync.value ?? [])
                .where((wallet) => wallet.isDebit && wallet.includeInBudget)
                .toList();
            WalletModel? selectedEligibleWallet;
            for (final wallet in eligibleWallets) {
              if (wallet.id == selectedWallet?.id) {
                selectedEligibleWallet = wallet;
                break;
              }
            }

            String? error;
            if (amountController.text.isNotEmpty) {
              if (amount < 0.01) {
                error = 'Enter an amount of at least ₱0.01';
              } else if (amount > liveGoal.currentAmount) {
                error =
                    'Exceeds available funds (${formatPeso(liveGoal.currentAmount)})';
              }
            }

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 24.h,
                left: 24.w,
                right: 24.w,
                top: 20.h,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WidgetText(
                      text: 'Emergency Release',
                      fontWeight: FontWeight.bold,
                      fontSize: 18.sp,
                    ),
                    SizedBox(height: 4.h),
                    WidgetText(
                      text:
                          'Move available goal funds to a budget account without completing the goal.',
                      fontSize: 12.sp,
                      textColor: Colors.grey,
                    ),
                    SizedBox(height: 12.h),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: Colors.deepOrange.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color: Colors.deepOrange.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const WidgetText(
                            text: 'AVAILABLE GOAL FUNDS',
                            fontSize: 11,
                            textColor: Colors.grey,
                          ),
                          WidgetText(
                            text: formatPeso(liveGoal.currentAmount),
                            fontSize: 18.sp,
                            fontWeight: FontWeight.bold,
                            textColor: Colors.deepOrange,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 16.h),
                    WidgetTextField(
                      controller: amountController,
                      keyboardType: TextInputType.number,
                      hintText: 'Amount to release',
                      prefixText: '₱ ',
                      inputFormatters: [CurrencyInputFormatter()],
                      iconData: Ionicons.cash_outline,
                      onChanged: (_) => setModalState(() {}),
                      maxValue: 999999999,
                    ),
                    if (error != null) ...[
                      SizedBox(height: 4.h),
                      WidgetText(
                        text: error,
                        textColor: Colors.red,
                        fontSize: 12.sp,
                      ),
                    ],
                    SizedBox(height: 16.h),
                    const WidgetText(
                      text: 'Destination account',
                      fontWeight: FontWeight.w500,
                    ),
                    SizedBox(height: 8.h),
                    walletsAsync.when(
                      data: (_) => eligibleWallets.isEmpty
                          ? const WidgetText(
                              text:
                                  'No budget-included debit accounts are available.',
                              textColor: Colors.grey,
                            )
                          : Wrap(
                              spacing: 8.w,
                              runSpacing: 8.h,
                              children: eligibleWallets.map((wallet) {
                                final isSelected =
                                    selectedEligibleWallet?.id == wallet.id;
                                return GestureDetector(
                                  onTap: () => setModalState(
                                    () => selectedWallet = wallet,
                                  ),
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 12.w,
                                      vertical: 8.h,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? Colors.deepOrange.withValues(
                                              alpha: 0.15,
                                            )
                                          : Theme.of(context)
                                                .colorScheme
                                                .surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(12.r),
                                      border: Border.all(
                                        color: isSelected
                                            ? Colors.deepOrange
                                            : Colors.transparent,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Ionicons.wallet_outline,
                                          size: 18.sp,
                                          color: isSelected
                                              ? Colors.deepOrange
                                              : Colors.grey,
                                        ),
                                        SizedBox(width: 6.w),
                                        WidgetText(
                                          text: wallet.name,
                                          fontSize: 12.sp,
                                          fontWeight: isSelected
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                          textColor: isSelected
                                              ? Colors.deepOrange
                                              : null,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (_, __) =>
                          const WidgetText(text: 'Failed to load accounts'),
                    ),
                    SizedBox(height: 20.h),
                    WidgetButton(
                      text: 'Release funds',
                      onPressed:
                          error != null ||
                              amount < 0.01 ||
                              selectedEligibleWallet == null
                          ? null
                          : () async {
                              final goalService = ref.read(goalServiceProvider);
                              if (goalService == null) return;

                              try {
                                await goalService.releaseEmergencyFunds(
                                  goalId: liveGoal.id,
                                  destinationWalletId:
                                      selectedEligibleWallet!.id,
                                  amount: amount,
                                );
                                if (sheetContext.mounted) {
                                  Navigator.of(sheetContext).pop();
                                }
                                if (parentContext.mounted) {
                                  ScaffoldMessenger.of(
                                    parentContext,
                                  ).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Emergency funds released.',
                                      ),
                                    ),
                                  );
                                }
                              } catch (e) {
                                if (sheetContext.mounted) {
                                  ScaffoldMessenger.of(
                                    sheetContext,
                                  ).showSnackBar(
                                    SnackBar(
                                      content: Text('Failed to release: $e'),
                                    ),
                                  );
                                }
                              }
                            },
                    ),
                    SizedBox(height: 8.h),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showContributionOptions(
    BuildContext context,
    WidgetRef ref, {
    required String contributionId,
    required double amount,
    required String walletName,
    required String dateStr,
    required bool isEmergencyRelease,
    required bool isComplete,
  }) {
    final parentContext = context;
    final isReadOnly =
        isEmergencyRelease || isComplete || contributionId.isEmpty;
    final detailTitle = isEmergencyRelease
        ? 'Emergency Release Details'
        : 'Contribution Details';

    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.all(20.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WidgetText(
                text: detailTitle,
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 16.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const WidgetText(text: 'Amount', textColor: Colors.grey),
                  WidgetText(
                    text:
                        '${isEmergencyRelease ? '-' : ''}${formatPeso(amount)}',
                    fontWeight: FontWeight.w600,
                    textColor: isEmergencyRelease ? Colors.red : null,
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  WidgetText(
                    text: isEmergencyRelease ? 'To' : 'From',
                    textColor: Colors.grey,
                  ),
                  WidgetText(text: walletName, fontWeight: FontWeight.w500),
                ],
              ),
              if (dateStr.isNotEmpty) ...[
                SizedBox(height: 8.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const WidgetText(text: 'Date', textColor: Colors.grey),
                    WidgetText(text: dateStr, fontSize: 12.sp),
                  ],
                ),
              ],
              SizedBox(height: 24.h),
              if (isReadOnly)
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: WidgetText(
                    text: isEmergencyRelease
                        ? 'Emergency releases are recorded permanently and cannot be removed.'
                        : isComplete
                        ? 'Completed goal contributions are locked and cannot be removed.'
                        : 'This contribution is unavailable for removal.',
                    fontSize: 12.sp,
                    textColor: Colors.grey,
                  ),
                )
              else
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _confirmRemoveContribution(
                        parentContext,
                        ref,
                        contributionId: contributionId,
                        amount: amount,
                        walletName: walletName,
                      );
                    },
                    icon: const Icon(Ionicons.trash_outline, size: 18),
                    label: const Text('Remove Contribution'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 14.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                  ),
                ),
              SizedBox(height: 8.h),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmRemoveContribution(
    BuildContext context,
    WidgetRef ref, {
    required String contributionId,
    required double amount,
    required String walletName,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Contribution'),
        content: Text(
          'Remove ${formatPeso(amount)} from this goal? The balance will be refunded to $walletName.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final goalService = ref.read(goalServiceProvider);
    if (goalService == null) return;

    try {
      await goalService.removeContribution(
        goalId: goal.id,
        contributionId: contributionId,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Contribution removed and balance refunded'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to remove: $e')));
      }
    }
  }
}
