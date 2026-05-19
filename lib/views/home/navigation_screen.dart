import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/views/chatbot/chatbot_screen.dart';
import 'package:spendsmart/views/envelope/presentation/envelope_screen.dart';
import 'package:spendsmart/views/envelope/widgets/subscription_modal.dart';
import 'package:spendsmart/views/goal/presentation/goal_screen.dart';
import 'package:spendsmart/views/home/trial_expired_gate.dart';
import 'package:spendsmart/views/home/widgets/transaction_selector_sheet.dart';
import 'package:spendsmart/views/insights/presentation/insights_screen.dart';
import 'package:spendsmart/views/profile/presentation/profile_screen.dart';

class NavigationScreen extends ConsumerStatefulWidget {
  const NavigationScreen({super.key});

  @override
  ConsumerState<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends ConsumerState<NavigationScreen> {
  int _selectedIndex = 0;

  final List<Widget> _pages = [
    const EnvelopeScreen(),
    const GoalsScreen(),
    const InsightsScreen(),
    const ProfileScreen(),
  ];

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

    if (user != null && user.isTrialExpired) {
      return const TrialExpiredGate();
    }

    final trialDaysLeft = user?.trialDaysLeft ?? 0;
    final showTrialBanner =
        user != null && user.isTrialActive && trialDaysLeft <= 7;

    return Scaffold(
      body: Stack(
        children: [
          Column(
            children: [
              if (showTrialBanner)
                GestureDetector(
                  onTap: () => handleGoPremium(context),
                  child: Container(
                    width: double.infinity,
                    color: Colors.amber.shade700,
                    padding: EdgeInsets.symmetric(
                      vertical: 6.h,
                      horizontal: 16.w,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Ionicons.time_outline,
                          size: 12.sp,
                          color: Colors.white,
                        ),
                        SizedBox(width: 6.w),
                        WidgetText(
                          text:
                              "$trialDaysLeft day${trialDaysLeft == 1 ? '' : 's'} left in trial — Upgrade now",
                          fontSize: 11.sp,
                          textColor: Colors.white,
                          fontWeight: FontWeight.bold,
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
          Positioned(
            bottom: 10.h,
            right: 16.w,
            child: FloatingActionButton.small(
              heroTag: 'ai_chat',
              onPressed: () => context.navigateTo(const ChatbotScreen()),
              backgroundColor: Colors.deepPurple,
              shape: const CircleBorder(),
              child: Icon(
                Ionicons.chatbubble_ellipses,
                size: 18.sp,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'add_expense',
        onPressed: () => showTransactionSelectorSheet(context),
        backgroundColor: AppColors.primary,
        shape: const CircleBorder(),
        child: const Icon(Ionicons.add, size: 30, color: Colors.white),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        color:
            Theme.of(context).bottomAppBarTheme.color ??
            Theme.of(context).colorScheme.surface,
        shape: const CircularNotchedRectangle(),
        notchMargin: 8.0,
        child: SizedBox(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Row(
                children: [
                  _navItem(
                    Ionicons.wallet_outline,
                    Ionicons.wallet,
                    "Envelopes",
                    0,
                  ),
                  _navItem(Ionicons.star_outline, Ionicons.star, "Goals", 1),
                ],
              ),
              Row(
                children: [
                  _navItem(
                    Ionicons.analytics_outline,
                    Ionicons.analytics,
                    "Insights",
                    2,
                  ),
                  _navItem(
                    Ionicons.person_outline,
                    Ionicons.person,
                    "Profile",
                    3,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem(IconData icon, IconData activeIcon, String label, int index) {
    bool isActive = _selectedIndex == index;
    final inactiveColor = Theme.of(context).brightness == Brightness.dark
        ? Colors.grey.shade500
        : Colors.grey;
    return MaterialButton(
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
}
