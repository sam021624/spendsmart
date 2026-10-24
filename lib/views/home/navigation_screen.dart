import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/trial_warning_config.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/providers/trial_warning_config_provider.dart';
import 'package:spendsmart/views/envelope/presentation/envelope_screen.dart';
import 'package:spendsmart/views/envelope/widgets/subscription_modal.dart';
import 'package:spendsmart/views/home/trial_expired_gate.dart';
import 'package:spendsmart/views/home/widgets/transaction_selector_sheet.dart';
import 'package:spendsmart/views/insights/presentation/insights_screen.dart';
import 'package:spendsmart/views/plan/presentation/plan_screen.dart';
import 'package:spendsmart/views/profile/presentation/wallet_screen.dart';

import 'package:spendsmart/providers/wallet_provider.dart';
import 'package:spendsmart/services/tutorial_coach_service.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';

class NavigationScreen extends ConsumerStatefulWidget {
  final bool showPremiumSuccess;

  const NavigationScreen({super.key, this.showPremiumSuccess = false});

  @override
  ConsumerState<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends ConsumerState<NavigationScreen> {
  final GlobalKey _balanceVisibilityTutorialKey = GlobalKey();
  final GlobalKey _profileTutorialKey = GlobalKey();
  final GlobalKey _addAccountTutorialKey = GlobalKey();
  final GlobalKey _homeTabTutorialKey = GlobalKey();
  final GlobalKey _budgetTabTutorialKey = GlobalKey();
  final GlobalKey _planTabTutorialKey = GlobalKey();
  final GlobalKey _historyTabTutorialKey = GlobalKey();
  final GlobalKey _quickAddTutorialKey = GlobalKey();

  int _selectedIndex = 0;
  bool _overviewScheduled = false;
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = [
      WalletScreen(
        balanceVisibilityTutorialKey: _balanceVisibilityTutorialKey,
        profileTutorialKey: _profileTutorialKey,
        addAccountTutorialKey: _addAccountTutorialKey,
      ),
      const EnvelopeScreen(),
      const PlanScreen(),
      const InsightsScreen(),
    ];
    if (widget.showPremiumSuccess) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You are now subscribed to SpendSmart Premium!'),
          ),
        );
      });
    }
    // Trigger background bank balance refresh once user data is ready
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshBankBalanceWhenReady();
    });
  }

  Future<void> _showOverviewTutorial(String userId) async {
    await TutorialCoachService.showOnce(
      context: context,
      tutorialId: 'home_overview',
      userId: userId,
      steps: [
        CoachMarkStep(
          id: 'balance_privacy',
          targetKey: _balanceVisibilityTutorialKey,
          title: 'Protect your balances',
          description:
              'Use this button to hide or reveal monetary amounts when using SpendSmart in public.',
          shape: ShapeLightFocus.Circle,
        ),
        CoachMarkStep(
          id: 'profile',
          targetKey: _profileTutorialKey,
          title: 'Your profile',
          description:
              'Update your details, security preferences, subscription, and account settings here.',
          shape: ShapeLightFocus.Circle,
        ),
        CoachMarkStep(
          id: 'add_account',
          targetKey: _addAccountTutorialKey,
          title: 'Add an account',
          description:
              'Create a cash, bank, or e-wallet account and track its current balance.',
          align: ContentAlign.top,
        ),
        CoachMarkStep(
          id: 'home_tab',
          targetKey: _homeTabTutorialKey,
          title: 'Home',
          description:
              'Review total balances, open account transactions, and link supported banks or e-wallets.',
          align: ContentAlign.top,
        ),
        CoachMarkStep(
          id: 'budget_tab',
          targetKey: _budgetTabTutorialKey,
          title: 'Budget',
          description:
              'Assign money to Needs and Wants envelopes. Tap an envelope for expenses or long-press it for more actions.',
          align: ContentAlign.top,
        ),
        CoachMarkStep(
          id: 'plan_tab',
          targetKey: _planTabTutorialKey,
          title: 'Plan',
          description:
              'Manage savings goals, bill envelopes, and recurring expenses.',
          align: ContentAlign.top,
        ),
        CoachMarkStep(
          id: 'history_tab',
          targetKey: _historyTabTutorialKey,
          title: 'History and insights',
          description:
              'View AI insights, filter spending periods, review transactions, and export records.',
          align: ContentAlign.top,
        ),
        CoachMarkStep(
          id: 'quick_add',
          targetKey: _quickAddTutorialKey,
          title: 'Quick Add',
          description:
              'Use this menu for the AI assistant, transfers, income, and expense logging.',
          align: ContentAlign.top,
          shape: ShapeLightFocus.Circle,
        ),
      ],
    );
  }

  void _scheduleOverviewTutorial(String userId) {
    if (_overviewScheduled || widget.showPremiumSuccess) return;
    _overviewScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showOverviewTutorial(userId);
    });
  }

  Future<void> _refreshBankBalanceWhenReady() async {
    // Wait for user data to be loaded before refreshing bank balances
    final userData = ref.read(userDataProvider).value;
    if (userData != null) {
      ref.read(walletNotifierProvider.notifier).refresh();
    } else {
      // Listen for user data to become available, then refresh
      ref.listenManual(userDataProvider, (prev, next) {
        if (next.value != null && (prev?.value == null)) {
          ref.read(walletNotifierProvider.notifier).refresh();
        }
      });
    }
  }

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(userDataProvider);

    if (userAsync.isLoading) {
      return const Scaffold(body: SizedBox.shrink());
    }

    final user = userAsync.value;
    final trialWarningConfig =
        ref.watch(trialWarningConfigProvider).value ??
        const TrialWarningConfig();

    if (user != null && user.isTrialExpired) {
      return const TrialExpiredGate();
    }
    if (user?.onboardingCompleted == true) {
      _scheduleOverviewTutorial(user!.uid);
    }

    final trialDaysLeft = user?.trialDaysLeft ?? 0;
    final showTrialBanner =
        user != null &&
        user.isTrialActive &&
        trialWarningConfig.isActive &&
        trialWarningConfig.warningDays.contains(trialDaysLeft);

    return Scaffold(
      body: Column(
        children: [
          if (showTrialBanner)
            GestureDetector(
              onTap: () => handleGoPremium(context),
              child: Container(
                width: double.infinity,
                color: _colorFromHex(
                  trialWarningConfig.backgroundColorHex,
                  Colors.amber.shade700,
                ),
                padding: EdgeInsets.symmetric(vertical: 6.h, horizontal: 16.w),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Ionicons.time_outline,
                      size: 12.sp,
                      color: _colorFromHex(
                        trialWarningConfig.textColorHex,
                        Colors.white,
                      ),
                    ),
                    SizedBox(width: 6.w),
                    Flexible(
                      child: WidgetText(
                        text: _trialWarningText(
                          trialWarningConfig,
                          trialDaysLeft,
                        ),
                        fontSize: 11.sp,
                        textColor: _colorFromHex(
                          trialWarningConfig.textColorHex,
                          Colors.white,
                        ),
                        fontWeight: FontWeight.bold,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: IndexedStack(index: _selectedIndex, children: _pages),
          ),
        ],
      ),
      bottomNavigationBar: BottomAppBar(
        color:
            Theme.of(context).bottomAppBarTheme.color ??
            Theme.of(context).colorScheme.surface,
        child: SizedBox(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _navItem(
                Ionicons.home_outline,
                Ionicons.home,
                "Home",
                0,
                tutorialKey: _homeTabTutorialKey,
              ),
              _navItem(
                Ionicons.wallet_outline,
                Ionicons.wallet,
                "Budget",
                1,
                tutorialKey: _budgetTabTutorialKey,
              ),
              _navItem(
                Ionicons.grid_outline,
                Ionicons.grid,
                "Plan",
                2,
                tutorialKey: _planTabTutorialKey,
              ),
              _navItem(
                Ionicons.time_outline,
                Ionicons.time,
                "History",
                3,
                tutorialKey: _historyTabTutorialKey,
              ),
              _buildAddButton(),
            ],
          ),
        ),
      ),
    );
  }

  String _trialWarningText(TrialWarningConfig config, int daysLeft) {
    final fallback =
        '$daysLeft day${daysLeft == 1 ? '' : 's'} left in trial — Upgrade now';
    final message = config.warningText.trim().isEmpty
        ? fallback
        : config.warningText.trim();
    return message
        .replaceAll('{{daysLeft}}', daysLeft.toString())
        .replaceAll('{daysLeft}', daysLeft.toString());
  }

  Color _colorFromHex(String value, Color fallback) {
    final normalized = value.trim().replaceFirst('#', '');
    final colorValue = normalized.length == 6 ? 'FF$normalized' : normalized;
    final parsedValue = int.tryParse(colorValue, radix: 16);
    return parsedValue == null ? fallback : Color(parsedValue);
  }

  Widget _navItem(
    IconData icon,
    IconData activeIcon,
    String label,
    int index, {
    GlobalKey? tutorialKey,
  }) {
    bool isActive = _selectedIndex == index;
    final inactiveColor = Theme.of(context).brightness == Brightness.dark
        ? Colors.grey.shade500
        : Colors.grey;
    return MaterialButton(
      key: tutorialKey,
      minWidth: 40,
      onPressed: () => _onItemTapped(index),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isActive ? activeIcon : icon,
            color: isActive ? AppColors.primary : inactiveColor,
          ),
          WidgetText(text: label, fontSize: 10.sp),
        ],
      ),
    );
  }

  Widget _buildAddButton() {
    return GestureDetector(
      key: _quickAddTutorialKey,
      onTap: () => showTransactionSelectorSheet(context),
      child: Container(
        width: 42,
        height: 42,
        decoration: const BoxDecoration(
          color: AppColors.primary,
          shape: BoxShape.circle,
        ),
        child: const Icon(Ionicons.add, size: 24, color: Colors.white),
      ),
    );
  }
}
