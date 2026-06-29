import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/services/auth_service.dart';
import 'package:spendsmart/services/biometric_service.dart';
import 'package:spendsmart/views/auth/sign_up/presentation/biometric_setup_screen.dart';
import 'package:spendsmart/views/onboarding/subscription_info_screen.dart';

class OtpScreen extends ConsumerStatefulWidget {
  final String email;
  final String password;
  final String username;
  final String phoneNumber;

  const OtpScreen({
    super.key,
    required this.email,
    required this.password,
    required this.username,
    required this.phoneNumber,
  });

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  final List<TextEditingController> _controllers = List.generate(
    6,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());

  bool _isVerifying = false;
  bool _isResending = false;
  String? _error;

  String get _otp => _controllers.map((c) => c.text).join();

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _verify() async {
    if (_otp.length < 6) return;
    setState(() {
      _isVerifying = true;
      _error = null;
    });

    try {
      final verify = FirebaseFunctions.instance.httpsCallable('verifyOtp');
      await verify.call({'email': widget.email, 'code': _otp});

      // OTP verified — create the account
      final user = await AuthService().signUp(
        email: widget.email,
        password: widget.password,
        username: widget.username,
        phoneNumber: widget.phoneNumber,
      );

      if (!mounted) return;
      if (user != null) {
        final biometricsAvailable = await BiometricService.isAvailable();
        if (!mounted) return;
        if (biometricsAvailable) {
          context.pushAndClear(
            BiometricSetupScreen(
              uid: user.uid,
              email: widget.email,
              password: widget.password,
            ),
          );
        } else {
          context.pushAndClear(const SubscriptionInfoScreen());
        }
      } else {
        setState(() => _error = "Account creation failed. Please try again.");
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _error = e.code == 'email-already-in-use'
            ? "This email is already registered. Please sign in instead."
            : "Account creation failed: ${e.message}";
      });
    } on FirebaseFunctionsException catch (e) {
      setState(() {
        _error = switch (e.code) {
          'unauthenticated' => "Incorrect code. Please try again.",
          'deadline-exceeded' => "Code expired. Request a new one.",
          'already-exists' => "Code already used. Request a new one.",
          _ => "Verification failed. Please try again.",
        };
      });
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _isResending = true;
      _error = null;
    });
    try {
      final send = FirebaseFunctions.instance.httpsCallable('sendOtp');
      await send.call({'email': widget.email});
      for (final c in _controllers) {
        c.clear();
      }
      _focusNodes[0].requestFocus();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("New code sent!")));
      }
    } catch (_) {
      setState(() => _error = "Failed to resend. Try again.");
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(forceMaterialTransparency: true),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 16.h),
              WidgetText(
                text: "Verify your email",
                fontSize: 22.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 8.h),
              WidgetText(
                text: "We sent a 6-digit code to ${widget.email}",
                fontSize: 13.sp,
                textColor: Colors.grey,
              ),
              SizedBox(height: 32.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(6, (i) => _buildBox(i)),
              ),
              if (_error != null) ...[
                SizedBox(height: 12.h),
                WidgetText(
                  text: _error!,
                  textColor: Colors.red,
                  fontSize: 12.sp,
                ),
              ],
              SizedBox(height: 32.h),
              WidgetButton(
                text: _isVerifying ? "Verifying..." : "Verify",
                onPressed: (_otp.length < 6 || _isVerifying) ? null : _verify,
              ),
              SizedBox(height: 16.h),
              Center(
                child: GestureDetector(
                  onTap: _isResending ? null : _resend,
                  child: WidgetText(
                    text: _isResending ? "Sending..." : "Resend code",
                    textColor: AppColors.primary,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBox(int index) {
    return SizedBox(
      width: 46.w,
      height: 56.h,
      child: TextField(
        controller: _controllers[index],
        focusNode: _focusNodes[index],
        textAlign: TextAlign.center,
        keyboardType: TextInputType.number,
        maxLength: 1,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.bold),
        decoration: InputDecoration(
          counterText: '',
          contentPadding: EdgeInsets.zero,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.r),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.r),
            borderSide: const BorderSide(color: AppColors.primary, width: 2),
          ),
        ),
        onChanged: (val) {
          if (val.isNotEmpty && index < 5) {
            _focusNodes[index + 1].requestFocus();
          } else if (val.isEmpty && index > 0) {
            _focusNodes[index - 1].requestFocus();
          }
          setState(() {});
          if (_otp.length == 6) _verify();
        },
      ),
    );
  }
}
