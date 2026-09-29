import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';

class CoachMarkStep {
  const CoachMarkStep({
    required this.id,
    required this.targetKey,
    required this.title,
    required this.description,
    this.align = ContentAlign.bottom,
    this.shape = ShapeLightFocus.RRect,
    this.radius = 12,
  });

  final String id;
  final GlobalKey targetKey;
  final String title;
  final String description;
  final ContentAlign align;
  final ShapeLightFocus shape;
  final double radius;
}

/// Coordinates versioned, per-user coach marks and prevents overlapping tours.
class TutorialCoachService {
  TutorialCoachService._();

  static const _tutorialVersion = 'v1';
  static bool _isShowing = false;

  static Future<bool> showOnce({
    required BuildContext context,
    required String tutorialId,
    required List<CoachMarkStep> steps,
    String? userId,
  }) async {
    if (_isShowing || steps.isEmpty) return false;

    final scopeId =
        userId ?? FirebaseAuth.instance.currentUser?.uid ?? 'device';
    final preferenceKey = 'tutorial.$tutorialId.$_tutorialVersion.$scopeId';
    final preferences = await SharedPreferences.getInstance();
    if (preferences.getBool(preferenceKey) ?? false) return false;

    await WidgetsBinding.instance.endOfFrame;
    if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) {
      return false;
    }
    if (!steps.every((step) => _isTargetReady(step.targetKey))) {
      return false;
    }

    _isShowing = true;
    void release() => _isShowing = false;

    TutorialCoachMark(
      targets: [
        for (var index = 0; index < steps.length; index++)
          _buildTarget(steps[index], isLast: index == steps.length - 1),
      ],
      colorShadow: AppColors.black,
      opacityShadow: 0.88,
      paddingFocus: 8,
      pulseEnable: true,
      useSafeArea: true,
      disableBackButton: true,
      textSkip: 'Skip tour',
      textStyleSkip: TextStyle(
        color: AppColors.white,
        fontSize: 12.sp,
        fontWeight: FontWeight.w600,
      ),
      backgroundSemanticLabel: 'SpendSmart feature tutorial',
      onFinish: release,
      onSkip: () {
        release();
        return true;
      },
    ).show(context: context, rootOverlay: true);

    await preferences.setBool(preferenceKey, true);
    return true;
  }

  static bool _isTargetReady(GlobalKey targetKey) {
    final renderObject = targetKey.currentContext?.findRenderObject();
    return renderObject is RenderBox &&
        renderObject.attached &&
        renderObject.hasSize &&
        renderObject.size.width > 0 &&
        renderObject.size.height > 0;
  }

  static TargetFocus _buildTarget(CoachMarkStep step, {required bool isLast}) {
    return TargetFocus(
      identify: step.id,
      keyTarget: step.targetKey,
      shape: step.shape,
      radius: step.radius.r,
      paddingFocus: 8,
      enableOverlayTab: false,
      enableTargetTab: false,
      borderSide: const BorderSide(color: AppColors.primary, width: 2),
      contents: [
        TargetContent(
          align: step.align,
          padding: EdgeInsets.all(16.w),
          builder: (context, controller) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WidgetText(
                text: step.title,
                fontSize: 20.sp,
                fontWeight: FontWeight.bold,
                textColor: AppColors.white,
              ),
              SizedBox(height: 8.h),
              WidgetText(
                text: step.description,
                fontSize: 13.sp,
                textColor: AppColors.white.withValues(alpha: 0.9),
              ),
              SizedBox(height: 16.h),
              WidgetButton(
                text: isLast ? 'Done' : 'Next',
                width: 120.w,
                height: 48.h,
                color: AppColors.white,
                textColor: AppColors.primary,
                adaptWhiteBackgroundForDarkMode: false,
                onPressed: controller.next,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
