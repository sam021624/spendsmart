import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/constants/app_sizes.dart';
import 'package:spendsmart/common/constants/icon_routes.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_icon.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/helper/validators.dart';
import 'package:spendsmart/models/onboarding_model.dart';
import 'package:spendsmart/providers/onboarding_provider.dart';
import 'package:spendsmart/services/auth_service.dart';
import 'package:spendsmart/services/biometric_service.dart';
import 'package:spendsmart/views/auth/forgot_password/forgot_password_screen.dart';
import 'package:spendsmart/views/auth/sign_up/presentation/complete_profile_screen.dart';
import 'package:spendsmart/views/auth/sign_up/presentation/sign_up_screen.dart';
import 'package:spendsmart/views/home/navigation_screen.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  bool _isLoading = false;
  bool _rememberMe = false;
  bool _biometricsEnabled = false;

  // Cooldown state
  int _failedAttempts = 0;
  bool _isLockedOut = false;
  Duration _cooldownRemaining = Duration.zero;
  Timer? _cooldownTimer;

  static const String _rememberMeKey = 'rememberMe';
  static const String _emailKey = 'savedEmail';
  static const String _passwordKey = 'savedPassword';

  // Cooldown persistence keys
  static const String _failedAttemptsKey = 'failedLoginAttempts';
  static const String _lockoutEndKey = 'loginLockoutEnd';

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
    _checkBiometrics();
    _restoreCooldownState();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  /// Returns the cooldown duration based on how many times the user
  /// has been locked out. First lockout (after 3 fails) = 2 min,
  /// second lockout (after next fail) = 5 min, then keeps doubling.
  Duration _getCooldownDuration() {
    // Number of times the user has hit a lockout threshold
    // First lockout triggers at 3 attempts, subsequent at each additional fail
    if (_failedAttempts <= 3) return const Duration(minutes: 2);
    if (_failedAttempts == 4) return const Duration(minutes: 5);
    // Escalate: 10, 20, 40... minutes for continued failures
    final escalation = _failedAttempts - 4;
    return Duration(minutes: 10 * (1 << (escalation - 1)).clamp(1, 64));
  }

  Future<void> _restoreCooldownState() async {
    final prefs = await SharedPreferences.getInstance();
    _failedAttempts = prefs.getInt(_failedAttemptsKey) ?? 0;
    final lockoutEndMs = prefs.getInt(_lockoutEndKey) ?? 0;

    if (lockoutEndMs > 0) {
      final lockoutEnd = DateTime.fromMillisecondsSinceEpoch(lockoutEndMs);
      final now = DateTime.now();
      if (now.isBefore(lockoutEnd)) {
        _startCooldownTimer(lockoutEnd.difference(now));
      } else {
        // Lockout expired, clear persisted lockout time
        await prefs.remove(_lockoutEndKey);
      }
    }
  }

  Future<void> _persistCooldownState(Duration cooldown) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_failedAttemptsKey, _failedAttempts);
    final lockoutEnd = DateTime.now().add(cooldown);
    await prefs.setInt(_lockoutEndKey, lockoutEnd.millisecondsSinceEpoch);
  }

  Future<void> _clearCooldownState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_failedAttemptsKey);
    await prefs.remove(_lockoutEndKey);
  }

  void _startCooldownTimer(Duration duration) {
    setState(() {
      _isLockedOut = true;
      _cooldownRemaining = duration;
    });

    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _cooldownRemaining -= const Duration(seconds: 1);
        if (_cooldownRemaining.inSeconds <= 0) {
          _isLockedOut = false;
          _cooldownRemaining = Duration.zero;
          timer.cancel();
        }
      });
    });
  }

  void _handleFailedAttempt() {
    _failedAttempts++;
    if (_failedAttempts >= 3) {
      final cooldown = _getCooldownDuration();
      _persistCooldownState(cooldown);
      _startCooldownTimer(cooldown);
    } else {
      // Just persist the attempt count
      SharedPreferences.getInstance().then((prefs) {
        prefs.setInt(_failedAttemptsKey, _failedAttempts);
      });
    }
  }

  void _resetFailedAttempts() {
    _failedAttempts = 0;
    _cooldownTimer?.cancel();
    _isLockedOut = false;
    _cooldownRemaining = Duration.zero;
    _clearCooldownState();
  }

  String _formatCooldown(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  Future<void> _checkBiometrics() async {
    final enabled = await BiometricService.isEnabled();
    if (mounted) setState(() => _biometricsEnabled = enabled);
    if (enabled) _triggerBiometricLogin();
  }

  Future<void> _triggerBiometricLogin() async {
    final authenticated = await BiometricService.authenticate();
    if (!authenticated || !mounted) return;

    setState(() => _isLoading = true);
    final creds = await BiometricService.getCredentials();
    if (creds.email == null || creds.password == null) {
      setState(() => _isLoading = false);
      return;
    }

    final user = await AuthService().login(creds.email!, creds.password!);
    if (!mounted) return;
    if (user != null) {
      context.pushAndClear(const NavigationScreen());
    } else {
      await BiometricService.disable();
      setState(() {
        _isLoading = false;
        _biometricsEnabled = false;
      });
      WidgetSnackbar.showError(
        context: context,
        message:
            "Biometric login failed — credentials may have changed. Please sign in manually and re-enable biometrics in Security settings.",
      );
    }
  }

  Future<void> _loadSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _rememberMe = prefs.getBool(_rememberMeKey) ?? false;
      if (_rememberMe) {
        emailController.text = prefs.getString(_emailKey) ?? '';
        passwordController.text = prefs.getString(_passwordKey) ?? '';
      }
    });
  }

  Future<void> _saveOrClearCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    if (_rememberMe) {
      await prefs.setBool(_rememberMeKey, true);
      await prefs.setString(_emailKey, emailController.text.trim());
      await prefs.setString(_passwordKey, passwordController.text.trim());
    } else {
      await prefs.setBool(_rememberMeKey, false);
      await prefs.remove(_emailKey);
      await prefs.remove(_passwordKey);
    }
  }

  Future<void> submitLogin(BuildContext context) async {
    if (_isLockedOut) return;
    if (_formKey.currentState?.validate() ?? false) {
      setState(() => _isLoading = true);

      final user = await AuthService().login(
        emailController.text.trim(),
        passwordController.text.trim(),
      );

      if (user != null) {
        _resetFailedAttempts();
        await _saveOrClearCredentials();
        if (mounted) {
          WidgetSnackbar.showSuccess(
            context: context,
            title: "Welcome Back!",
            message: "You have successfully signed in.",
          );
          context.pushAndClear(const NavigationScreen());
        }
      } else {
        _handleFailedAttempt();
        setState(() => _isLoading = false);
        if (mounted) {
          WidgetSnackbar.showError(
            context: context,
            title: "Login Failed",
            message: _isLockedOut
                ? "Too many failed attempts. Try again in ${_formatCooldown(_cooldownRemaining)}."
                : "Please check your credentials and try again. (${3 - _failedAttempts} attempt${3 - _failedAttempts == 1 ? '' : 's'} remaining)",
          );
        }
      }
    }
  }

  Future<void> submitGoogleLogin() async {
    setState(() => _isLoading = true);

    try {
      final result = await ref.read(authServiceProvider).signInWithGoogle();
      final user = result.user;
      final isNewUser = result.isNewUser;

      if (!mounted) return;

      if (user != null) {
        if (isNewUser) {
          context.pushAndClear(
            CompleteProfileScreen(
              uid: user.uid,
              prefillUsername: user.displayName ?? '',
            ),
          );
        } else {
          WidgetSnackbar.showSuccess(
            context: context,
            title: "Welcome back!",
            message: "Signed in as ${user.displayName ?? user.email}",
          );
          context.pushAndClear(const NavigationScreen());
        }
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) debugPrint(e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final authData = ref.watch(authContentProvider('sign_in'));

    return Scaffold(
      body: authData.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => _buildBody(null),
        data: (data) => _buildBody(data),
      ),
    );
  }

  Widget _buildBody(OnboardingModel? data) {
    return SingleChildScrollView(
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSizes.defaultPaddingh),
          child: Form(
            key: _formKey,
            child: Column(
              spacing: 8.h,
              children: [
                WidgetIcon(imageLoc: data?.imageUrl ?? IconRoutes.loginIcon),
                _buildHeader(data),
                _buildForms(),
                _buildButtons(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(OnboardingModel? data) {
    return Column(
      children: [
        WidgetText(
          text: data?.title ?? 'Sign-In',
          fontSize: 16.sp,
          fontWeight: FontWeight.bold,
        ),
        SizedBox(height: 8.h),
        WidgetText(
          text: data?.description ?? 'Sign in to save your progress!',
          fontSize: 12.sp,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildForms() {
    return Column(
      children: [
        WidgetTextField(
          controller: emailController,
          hintText: 'Enter email',
          validator: Validators.validateEmail,
          maxLength: 50,
        ),
        SizedBox(height: 8.h),
        WidgetTextField(
          controller: passwordController,
          hintText: 'Enter password',
          obscureText: true,
          validator: Validators.validatePassword,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Checkbox(
                  value: _rememberMe,
                  activeColor: AppColors.primary,
                  onChanged: (val) => setState(() => _rememberMe = val!),
                ),
                WidgetText(text: 'Remember me', fontSize: 12.sp),
              ],
            ),
            GestureDetector(
              onTap: () => context.navigateTo(const ForgotPasswordScreen()),
              child: WidgetText(
                text: 'Forgot Password?',
                textColor: AppColors.primary,
                fontSize: 12.sp,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildButtons() {
    final bool loginDisabled = _isLoading || _isLockedOut;

    return Column(
      children: [
        WidgetButton(
          text: _isLockedOut
              ? 'Try again in ${_formatCooldown(_cooldownRemaining)}'
              : _isLoading
                  ? 'Signing In...'
                  : 'Sign In',
          onPressed: loginDisabled ? null : () => submitLogin(context),
          color: _isLockedOut ? AppColors.grey : AppColors.primary,
          textColor: Colors.white,
        ),
        SizedBox(height: 16.h),

        if (_biometricsEnabled) ...[
          WidgetButton(
            text: 'Sign in with Biometrics',
            icon: Icon(
              Ionicons.finger_print_outline,
              size: 20.sp,
              color: AppColors.primary,
            ),
            onPressed: _isLoading ? null : _triggerBiometricLogin,
            color: Colors.white,
            textColor: AppColors.primary,
          ),
          SizedBox(height: 16.h),
        ],

        Row(
          children: [
            Expanded(
              child: Divider(thickness: 1, indent: 100, color: AppColors.grey),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 10.w),
              child: WidgetText(
                text: "OR",
                fontSize: 10.sp,
                textColor: Colors.grey,
              ),
            ),
            const Expanded(
              child: Divider(
                thickness: 1,
                endIndent: 100,
                color: AppColors.grey,
              ),
            ),
          ],
        ),
        SizedBox(height: 16.h),

        // --- Google Sign-In Button ---
        WidgetButton(
          text: 'Continue with Google',
          icon: WidgetIcon(imageLoc: IconRoutes.googleIcon, height: 15.h),
          onPressed: _isLoading ? null : submitGoogleLogin,
          color: Colors.white,
          textColor: Colors.black,
        ),

        SizedBox(height: 8.h),
        WidgetButton(
          text: 'Create Account',
          onPressed: () => context.navigateTo(const SignUpScreen()),
          color: Colors.white,
          textColor: Colors.black,
        ),
        SizedBox(height: 16.h),
      ],
    );
  }
}
