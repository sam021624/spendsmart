import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/providers/onboarding_provider.dart';
import 'package:spendsmart/views/auth/sign_up/presentation/monthly_income_screen.dart';

class EnvelopeTemplateScreen extends ConsumerStatefulWidget {
  final String uid;
  const EnvelopeTemplateScreen({super.key, required this.uid});

  @override
  ConsumerState<EnvelopeTemplateScreen> createState() =>
      _EnvelopeTemplateScreenState();
}

class _EnvelopeTemplateScreenState
    extends ConsumerState<EnvelopeTemplateScreen> {
  final Set<String> _selected = {};
  bool _isSaving = false;

  @override
  Widget build(BuildContext context) {
    final templatesAsync = ref.watch(envelopeTemplatesProvider);

    return Scaffold(
      appBar: AppBar(forceMaterialTransparency: true),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WidgetText(
                text: "Set up your envelopes",
                fontSize: 22.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 4.h),
              WidgetText(
                text:
                    "Pick the categories you spend on. You can always add more later.",
                fontSize: 12.sp,
                textColor: Colors.grey,
              ),
              SizedBox(height: 12.h),
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.star_rounded,
                      color: AppColors.primary,
                      size: 18.sp,
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: WidgetText(
                        text:
                            "🎉 30-day free trial unlocked! Upgrade to Premium anytime to keep full access.",
                        fontSize: 11.sp,
                        textColor: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 12.h),
              Expanded(
                child: templatesAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, __) => const Center(
                    child: WidgetText(text: "Failed to load templates."),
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
                            spacing: 8.w,
                            children: [
                              Text(emoji, style: TextStyle(fontSize: 18.sp)),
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
              SizedBox(height: 16.h),
              WidgetButton(
                text: _isSaving
                    ? "Saving..."
                    : _selected.isEmpty
                    ? "Skip for now"
                    : "Continue (${_selected.length} selected)",
                onPressed: _isSaving ? null : () => _handleContinue(),
              ),
              SizedBox(height: 8.h),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleContinue() async {
    if (_selected.isEmpty) {
      context.navigateTo(
        MonthlyIncomeScreen(uid: widget.uid, selectedTemplates: const []),
      );
      return;
    }

    setState(() => _isSaving = true);

    final templatesAsync = ref.read(envelopeTemplatesProvider);
    final templates = templatesAsync.value ?? [];
    final selected = templates
        .where((t) => _selected.contains((t as Map)['id']))
        .cast<Map<String, dynamic>>()
        .toList();

    if (mounted) {
      context.navigateTo(
        MonthlyIncomeScreen(uid: widget.uid, selectedTemplates: selected),
      );
    }

    setState(() => _isSaving = false);
  }
}
