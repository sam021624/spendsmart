import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/models/wallet_model.dart';
import 'package:spendsmart/providers/onboarding_provider.dart';
import 'package:spendsmart/providers/onboarding_step_provider.dart';
import 'package:spendsmart/services/tutorial_coach_service.dart';
import 'package:spendsmart/views/home/navigation_screen.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';

class EnvelopeSetupScreen extends ConsumerStatefulWidget {
  final Map<WalletType, double> wallets;

  const EnvelopeSetupScreen({super.key, required this.wallets});

  @override
  ConsumerState<EnvelopeSetupScreen> createState() =>
      _EnvelopeSetupScreenState();
}

class _EnvelopeSetupScreenState extends ConsumerState<EnvelopeSetupScreen> {
  final Set<String> _selected = {};
  final GlobalKey _templatesTutorialKey = GlobalKey();
  final GlobalKey _continueTutorialKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showTutorial());
  }

  Future<void> _showTutorial() async {
    await TutorialCoachService.showOnce(
      context: context,
      tutorialId: 'envelope_setup',
      steps: [
        CoachMarkStep(
          id: 'templates',
          targetKey: _templatesTutorialKey,
          title: 'Choose budget categories',
          description:
              'Select the Needs and Wants envelopes you plan to use. Their budgets can be adjusted later.',
        ),
        CoachMarkStep(
          id: 'finish',
          targetKey: _continueTutorialKey,
          title: 'Finish setup',
          description:
              'Continue with your selections, or skip and create envelopes later from Budget.',
          align: ContentAlign.top,
        ),
      ],
    );
  }

  void _onContinue() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final templatesAsync = ref.read(envelopeTemplatesProvider);
    final templates = templatesAsync.value ?? [];

    final selectedTemplates = templates
        .where((t) => _selected.contains((t as Map)['id']))
        .cast<Map<String, dynamic>>()
        .toList();

    ref
        .read(onboardingStepProvider.notifier)
        .completeOnboarding(
          uid,
          widget.wallets,
          envelopeTemplates: selectedTemplates,
        );
  }

  @override
  Widget build(BuildContext context) {
    final templatesAsync = ref.watch(envelopeTemplatesProvider);
    final onboardingState = ref.watch(onboardingStepProvider);

    // Listen for completion to navigate to Dashboard
    ref.listen<OnboardingStepState>(onboardingStepProvider, (prev, next) {
      if (next.isCompleted) {
        context.pushAndClear(const NavigationScreen());
      } else if (next.error != null && prev?.error != next.error) {
        WidgetSnackbar.showError(context: context, message: next.error!);
      }
    });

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
                text: 'Set Up Your Envelopes',
                fontSize: 24.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 8.h),
              WidgetText(
                text:
                    'Pick the categories you spend on. You can allocate budgets later.',
                fontSize: 14.sp,
                textColor: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              SizedBox(height: 20.h),

              // Templates grid
              Expanded(
                key: _templatesTutorialKey,
                child: templatesAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, __) => const Center(
                    child: WidgetText(text: 'Failed to load templates.'),
                  ),
                  data: (templates) => GridView.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12.w,
                      mainAxisSpacing: 12.h,
                      childAspectRatio: 2.4,
                    ),
                    itemCount: templates.length,
                    itemBuilder: (context, i) {
                      final t = templates[i] as Map<String, dynamic>;
                      final id = t['id'] as String;
                      final name = t['name'] as String;
                      final emoji = t['emoji'] as String? ?? '📦';
                      final isSelected = _selected.contains(id);

                      return GestureDetector(
                        onTap: () => setState(() {
                          isSelected ? _selected.remove(id) : _selected.add(id);
                        }),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: EdgeInsets.symmetric(
                            horizontal: 12.w,
                            vertical: 8.h,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primary.withValues(alpha: 0.1)
                                : Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12.r),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary
                                  : Colors.transparent,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Text(emoji, style: TextStyle(fontSize: 18.sp)),
                              SizedBox(width: 8.w),
                              Expanded(
                                child: WidgetText(
                                  text: name,
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w600,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isSelected)
                                Icon(
                                  Icons.check_circle,
                                  color: AppColors.primary,
                                  size: 16.sp,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

              // Continue button
              SizedBox(height: 16.h),
              WidgetButton(
                key: _continueTutorialKey,
                text: onboardingState.isCompleting
                    ? 'Completing...'
                    : _selected.isEmpty
                    ? 'Skip for Now'
                    : 'Continue (${_selected.length} selected)',
                onPressed: onboardingState.isCompleting ? null : _onContinue,
              ),
              SizedBox(height: 16.h),
            ],
          ),
        ),
      ),
    );
  }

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
}
