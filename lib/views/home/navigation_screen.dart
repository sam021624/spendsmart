import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/providers/envelop_provider.dart';
import 'package:spendsmart/views/chatbot/chatbot_screen.dart';
import 'package:spendsmart/views/envelope/presentation/envelope_screen.dart';
import 'package:spendsmart/views/envelope/widgets/subscription_modal.dart';
import 'package:spendsmart/views/goal/presentation/goal_screen.dart';
import 'package:spendsmart/views/home/trial_expired_gate.dart';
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
        onPressed: () => _showTransactionModal(context),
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

  void _showTransactionModal(BuildContext context) {
    final TextEditingController amountController = TextEditingController();
    final TextEditingController productNameController = TextEditingController();

    final ValueNotifier<String?> selectedId = ValueNotifier<String?>(null);
    final ValueNotifier<double> selectedBudget = ValueNotifier<double>(0.0);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => Consumer(
        builder: (context, ref, child) {
          final envelopesAsync = ref.watch(envelopesStreamProvider);

          return Padding(
            padding: EdgeInsets.only(
              left: 20.w,
              right: 20.w,
              top: 20.h,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WidgetText(
                  text: "Log Expense",
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                ),
                SizedBox(height: 16.h),
                WidgetTextField(
                  controller: productNameController,
                  hintText: "What did you buy? (e.g. Starbucks)",
                  iconData: Ionicons.create_outline,
                ),
                SizedBox(height: 12.h),
                WidgetTextField(
                  controller: amountController,
                  hintText: "0.00",
                  prefixText: "₱ ",
                  inputFormatters: [CurrencyInputFormatter()],
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  iconData: Ionicons.cash_outline,
                ),
                SizedBox(height: 12.h),

                envelopesAsync.when(
                  data: (envelopes) {
                    final spendingEnvelopes = envelopes
                        .where((env) => env.type == 'spending')
                        .toList();

                    return DropdownButtonFormField<String>(
                      isExpanded: true,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(
                          Ionicons.wallet_outline,
                          color: AppColors.primary,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15.r),
                        ),
                        hintText: "Select Spending Category",
                      ),
                      items: spendingEnvelopes.map((env) {
                        final bool isZero = env.budgetAmount <= 0;
                        return DropdownMenuItem(
                          value: env.id,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              WidgetText(text: env.name, fontSize: 14.sp),
                              if (isZero)
                                WidgetText(
                                  text: "(Unallocated)",
                                  fontSize: 10.sp,
                                  textColor: Colors.redAccent,
                                  fontWeight: FontWeight.bold,
                                ),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        selectedId.value = val;
                        final match = spendingEnvelopes.firstWhere(
                          (e) => e.id == val,
                        );
                        selectedBudget.value = match.budgetAmount;
                      },
                    );
                  },
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => const WidgetText(
                    text: "Error loading categories",
                    textColor: Colors.red,
                  ),
                ),

                SizedBox(height: 20.h),

                ValueListenableBuilder<double>(
                  valueListenable: selectedBudget,
                  builder: (context, budget, child) {
                    final bool isBlocked =
                        budget <= 0 && selectedId.value != null;

                    return WidgetButton(
                      text: isBlocked
                          ? "Allocate Budget First"
                          : "Deduct from Envelope",
                      onPressed: isBlocked
                          ? null
                          : () async {
                              final amount = CurrencyInputFormatter.parse(
                                amountController.text,
                              );

                              if (selectedId.value != null && amount > 0) {
                                await ref
                                    .read(envelopeServiceProvider)!
                                    .addTransaction(
                                      envelopeId: selectedId.value!,
                                      amount: amount,
                                      productName: productNameController.text,
                                    );
                                if (context.mounted) Navigator.pop(context);
                              }
                            },
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
