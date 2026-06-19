import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/providers/onboarding_step_provider.dart';
import 'package:spendsmart/providers/wallet_setup_provider.dart';
import 'package:spendsmart/views/home/navigation_screen.dart';

class WalletSetupScreen extends ConsumerStatefulWidget {
  const WalletSetupScreen({super.key});

  @override
  ConsumerState<WalletSetupScreen> createState() => _WalletSetupScreenState();
}

class _WalletSetupScreenState extends ConsumerState<WalletSetupScreen> {
  final Map<WalletType, TextEditingController> _balanceControllers = {};

  /// The wallet types available as templates during onboarding.
  static const List<WalletType> _walletTemplates = [
    WalletType.cash,
    WalletType.gcash,
    WalletType.maya,
    WalletType.bpi,
    WalletType.unionbank,
    WalletType.security_bank,
  ];

  @override
  void dispose() {
    for (final controller in _balanceControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(WalletType type) {
    return _balanceControllers.putIfAbsent(type, () => TextEditingController());
  }

  void _onContinue() {
    final walletState = ref.read(walletSetupProvider);
    final notifier = ref.read(walletSetupProvider.notifier);

    // Validate all balances before proceeding
    if (!notifier.validateAll()) return;

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    // Build wallets map: selected wallets with their balance (default 0.0)
    final Map<WalletType, double> walletsMap = {};
    for (final entry in walletState.selectedWallets.entries) {
      walletsMap[entry.key] = entry.value ?? 0.0;
    }

    ref.read(onboardingStepProvider.notifier).completeOnboarding(uid, walletsMap);
  }

  @override
  Widget build(BuildContext context) {
    final walletState = ref.watch(walletSetupProvider);
    final onboardingState = ref.watch(onboardingStepProvider);

    // Listen for completion to navigate to Dashboard
    ref.listen<OnboardingStepState>(onboardingStepProvider, (prev, next) {
      if (next.isCompleted) {
        context.pushAndClear(const NavigationScreen());
      } else if (next.error != null && prev?.error != next.error) {
        WidgetSnackbar.showError(
          context: context,
          message: next.error!,
        );
      }
    });

    // Determine if Continue should be disabled (only if there's an active error)
    final hasActiveError = walletState.balanceErrors.values
        .any((error) => error != null);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 16.h),

              // Progress indicator
              _buildProgressIndicator(onboardingState),
              SizedBox(height: 24.h),

              // Header
              WidgetText(
                text: 'Set Up Your Wallets',
                fontSize: 24.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 8.h),
              WidgetText(
                text: 'Select the accounts you use and enter your current balance',
                fontSize: 14.sp,
                textColor: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              SizedBox(height: 24.h),

              // Wallet templates list
              Expanded(
                child: ListView.separated(
                  itemCount: _walletTemplates.length,
                  separatorBuilder: (_, __) => SizedBox(height: 12.h),
                  itemBuilder: (context, index) {
                    final type = _walletTemplates[index];
                    final isSelected = walletState.selectedWallets.containsKey(type);
                    final error = walletState.balanceErrors[type];

                    return _buildWalletTile(
                      type: type,
                      isSelected: isSelected,
                      error: error,
                    );
                  },
                ),
              ),

              // Continue button
              SizedBox(height: 16.h),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: (hasActiveError || onboardingState.isCompleting)
                      ? null
                      : _onContinue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    padding: EdgeInsets.symmetric(vertical: 14.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: onboardingState.isCompleting
                      ? SizedBox(
                          width: 20.w,
                          height: 20.h,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : WidgetText(
                          text: 'Continue',
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w600,
                          textColor: Colors.white,
                        ),
                ),
              ),
              SizedBox(height: 16.h),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Progress indicator
  // ---------------------------------------------------------------------------

  Widget _buildProgressIndicator(OnboardingStepState state) {
    final progress = (state.currentStep + 1) / state.totalSteps;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        WidgetText(
          text: 'Step ${state.currentStep + 1} of ${state.totalSteps}',
          fontSize: 12.sp,
          textColor: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        SizedBox(height: 8.h),
        ClipRRect(
          borderRadius: BorderRadius.circular(4.r),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6.h,
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            semanticsLabel: 'Onboarding progress: step ${state.currentStep + 1} of ${state.totalSteps}',
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Wallet tile
  // ---------------------------------------------------------------------------

  Widget _buildWalletTile({
    required WalletType type,
    required bool isSelected,
    required String? error,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: isSelected
            ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3)
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: isSelected
              ? Theme.of(context).colorScheme.primary
              : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Selectable header
          InkWell(
            onTap: () {
              ref.read(walletSetupProvider.notifier).toggleWallet(type);
              // Clear controller text when deselecting
              if (isSelected) {
                _balanceControllers[type]?.clear();
              }
            },
            borderRadius: BorderRadius.circular(12.r),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
              child: Row(
                children: [
                  _buildWalletIcon(type),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: WidgetText(
                      text: type.label,
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (isSelected)
                    Icon(
                      Icons.check_circle,
                      color: Theme.of(context).colorScheme.primary,
                      size: 22.sp,
                    ),
                ],
              ),
            ),
          ),

          // Balance input (shown when selected)
          if (isSelected) ...[
            Padding(
              padding: EdgeInsets.only(
                left: 16.w,
                right: 16.w,
                bottom: 14.h,
              ),
              child: TextField(
                controller: _controllerFor(type),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  CurrencyInputFormatter(),
                ],
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                decoration: InputDecoration(
                  hintText: '0.00',
                  hintStyle: TextStyle(color: Colors.grey.shade600),
                  prefixText: '₱ ',
                  prefixStyle: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 16,
                  ),
                  errorText: error,
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey.shade600
                          : AppColors.grey,
                    ),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: const BorderSide(
                      color: AppColors.primary,
                      width: 1.5,
                    ),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderSide: const BorderSide(color: Colors.red),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderSide: const BorderSide(color: Colors.red, width: 1.5),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 14.h,
                  ),
                ),
                onChanged: (value) {
                  // Strip commas before sending to provider for validation
                  final raw = value.replaceAll(',', '');
                  ref.read(walletSetupProvider.notifier).setBalance(type, raw);
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Wallet icon
  // ---------------------------------------------------------------------------

  Widget _buildWalletIcon(WalletType type) {
    final assetPath = type.iconAsset;

    if (assetPath != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8.r),
        child: Image.asset(
          assetPath,
          width: 36.w,
          height: 36.h,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildFallbackIcon(),
        ),
      );
    }

    return _buildFallbackIcon();
  }

  Widget _buildFallbackIcon() {
    return Container(
      width: 36.w,
      height: 36.h,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Icon(
        Icons.account_balance_wallet,
        size: 20.sp,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}
