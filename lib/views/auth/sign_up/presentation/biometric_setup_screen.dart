import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/services/biometric_service.dart';
import 'package:spendsmart/views/auth/sign_up/presentation/envelope_template_screen.dart';

class BiometricSetupScreen extends StatelessWidget {
  final String uid;
  final String email;
  final String password;

  const BiometricSetupScreen({
    super.key,
    required this.uid,
    required this.email,
    required this.password,
  });

  Future<void> _enable(BuildContext context) async {
    final authenticated = await BiometricService.authenticate();
    if (!authenticated) return;
    await BiometricService.enable(email: email, password: password);
    if (context.mounted) {
      context.navigateTo(EnvelopeTemplateScreen(uid: uid));
    }
  }

  void _skip(BuildContext context) {
    context.navigateTo(EnvelopeTemplateScreen(uid: uid));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(forceMaterialTransparency: true),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: EdgeInsets.all(24.w),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Ionicons.finger_print_outline,
                  size: 64.sp,
                  color: AppColors.primary,
                ),
              ),
              SizedBox(height: 32.h),
              WidgetText(
                text: "Enable Biometric Login",
                fontSize: 22.sp,
                fontWeight: FontWeight.bold,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 12.h),
              WidgetText(
                text:
                    "Sign in faster with your fingerprint or Face ID. You can always change this in Security settings.",
                fontSize: 13.sp,
                textColor: Colors.grey,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 48.h),
              WidgetButton(
                text: "Enable Biometrics",
                onPressed: () => _enable(context),
              ),
              SizedBox(height: 12.h),
              WidgetButton(
                text: "Skip for now",
                color: Colors.transparent,
                textColor: Colors.grey,
                onPressed: () => _skip(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
