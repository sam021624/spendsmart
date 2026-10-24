import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/providers/onboarding_step_provider.dart';
import 'package:spendsmart/providers/wallet_setup_provider.dart';
import 'package:spendsmart/services/tutorial_coach_service.dart';
import 'package:spendsmart/views/onboarding/envelope_setup_screen.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';

class WalletSetupScreen extends ConsumerStatefulWidget {
  const WalletSetupScreen({super.key});

  @override
  ConsumerState<WalletSetupScreen> createState() => _WalletSetupScreenState();
}

class _WalletSetupScreenState extends ConsumerState<WalletSetupScreen> {
  final Map<WalletType, TextEditingController> _balanceControllers = {};
  final GlobalKey _walletChoiceTutorialKey = GlobalKey();
  final GlobalKey _continueTutorialKey = GlobalKey();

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
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showTutorial());
  }

  Future<void> _showTutorial() async {
    await TutorialCoachService.showOnce(
      context: context,
      tutorialId: 'wallet_setup',
      steps: [
        CoachMarkStep(
          id: 'wallet_choice',
          targetKey: _walletChoiceTutorialKey,
          title: 'Choose your accounts',
          description:
              'Select each wallet, e-wallet, or bank you use and enter its current balance.',
        ),
        CoachMarkStep(
          id: 'continue',
          targetKey: _continueTutorialKey,
          title: 'Continue to envelopes',
          description:
              'You can edit or add more accounts later from the Home tab.',
          align: ContentAlign.top,
        ),
      ],
    );
  }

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

    // Build wallets map: selected wallets with their balance (default 0.0)
    final Map<WalletType, double> walletsMap = {};
    for (final entry in walletState.selectedWallets.entries) {
      walletsMap[entry.key] = entry.value ?? 0.0;
    }

    ref.read(onboardingStepProvider.notifier).nextStep();
    context.navigateTo(EnvelopeSetupScreen(wallets: walletsMap));
  }

  @override
  Widget build(BuildContext context) {
    final walletState = ref.watch(walletSetupProvider);
    final onboardingState = ref.watch(onboardingStepProvider);

    // Listen for errors
    ref.listen<OnboardingStepState>(onboardingStepProvider, (prev, next) {
      if (next.error != null && prev?.error != next.error) {
        WidgetSnackbar.showError(context: context, message: next.error!);
      }
    });

    // Determine if Continue should be disabled (only if there's an active error)
    final hasActiveError = walletState.balanceErrors.values.any(
      (error) => error != null,
    );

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
                text:
                    'Select the accounts you use and enter your current balance',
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
                    final isSelected = walletState.selectedWallets.containsKey(
                      type,
                    );
                    final error = walletState.balanceErrors[type];

                    return _buildWalletTile(
                      tutorialKey: index == 0 ? _walletChoiceTutorialKey : null,
                      type: type,
                      isSelected: isSelected,
                      error: error,
                    );
                  },
                ),
              ),

              // Continue button
              SizedBox(height: 16.h),
              WidgetButton(
                key: _continueTutorialKey,
                text: onboardingState.isCompleting
                    ? 'Completing...'
                    : 'Continue',
                onPressed: (hasActiveError || onboardingState.isCompleting)
                    ? null
                    : _onContinue,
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
        ),
        SizedBox(height: 8.h),
        ClipRRect(
          borderRadius: BorderRadius.circular(4.r),
          child: LinearProgressIndicator(
            value: progress,
            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
            backgroundColor: AppColors.primary.withValues(alpha: 0.15),
            minHeight: 6.h,
            semanticsLabel:
                'Onboarding progress: step ${state.currentStep + 1} of ${state.totalSteps}',
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Wallet tile
  // ---------------------------------------------------------------------------

  Widget _buildWalletTile({
    Key? tutorialKey,
    required WalletType type,
    required bool isSelected,
    required String? error,
  }) {
    return AnimatedContainer(
      key: tutorialKey,
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: isSelected
            ? Theme.of(
                context,
              ).colorScheme.primaryContainer.withValues(alpha: 0.3)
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
              padding: EdgeInsets.only(left: 16.w, right: 16.w, bottom: 14.h),
              child: WidgetTextField(
                controller: _controllerFor(type),
                hintText: '0.00',
                hintTextColor: Colors.grey.shade600,
                prefixText: '₱ ',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [CurrencyInputFormatter()],
                validator: (_) => error,
                onChanged: (value) {
                  // Strip commas before sending to provider for validation.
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
    final dimension = 40.r;

    return Container(
      width: dimension,
      height: dimension,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: assetPath == null
          ? Center(child: _buildFallbackIcon())
          : ClipOval(
              child: Image.asset(
                assetPath,
                width: dimension,
                height: dimension,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) =>
                    Center(child: _buildFallbackIcon()),
              ),
            ),
    );
  }

  Widget _buildFallbackIcon() {
    return Icon(
      Ionicons.wallet_outline,
      size: 20.sp,
      color: Theme.of(context).colorScheme.primary,
    );
  }
}
