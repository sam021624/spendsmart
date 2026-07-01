import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/constants/app_sizes.dart';
import 'package:spendsmart/common/constants/icon_routes.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_icon.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/helper/validators.dart';
import 'package:spendsmart/common/widgets/password_strength_indicator.dart';
import 'package:spendsmart/models/onboarding_model.dart';
import 'package:spendsmart/providers/onboarding_provider.dart';
import 'package:spendsmart/views/auth/sign_up/widgets/terms_and_agreements.dart';
import 'package:spendsmart/views/auth/sign_up/presentation/otp_screen.dart';

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController phoneNumberController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPassController = TextEditingController();

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  String _password = '';
  bool _passwordFocused = false;
  bool _confirmFocused = false;
  bool _isSending = false;
  bool _termsAccepted = false;
  late final FocusNode _passwordFocus;
  late final FocusNode _confirmFocus;

  @override
  void initState() {
    super.initState();
    _passwordFocus = FocusNode()
      ..addListener(() {
        setState(() => _passwordFocused = _passwordFocus.hasFocus);
      });
    _confirmFocus = FocusNode()
      ..addListener(() {
        setState(() => _confirmFocused = _confirmFocus.hasFocus);
      });
  }

  @override
  void dispose() {
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authData = ref.watch(authContentProvider('sign_up'));

    return Scaffold(
      appBar: AppBar(forceMaterialTransparency: true),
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
                _buildImage(data?.imageUrl ?? IconRoutes.loginIcon),
                _buildHeader(data),
                _buildForms(),
                _buildTermsAndAgreement(),
                _buildButton(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImage(String imageUrl) {
    return WidgetIcon(imageLoc: imageUrl);
  }

  Widget _buildHeader(OnboardingModel? data) {
    return Column(
      children: [
        WidgetText(
          text: data?.title ?? 'Sign-Up',
          fontSize: 16.sp,
          fontWeight: FontWeight.bold,
        ),
        SizedBox(height: 4.h),
        WidgetText(
          text: data?.description ?? 'Sign up to create an account!',
          fontSize: 12.sp,
          fontWeight: FontWeight.normal,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildForms() {
    return Column(
      spacing: 8.h,
      children: [
        WidgetTextField(
          controller: usernameController,
          hintText: 'Enter username',
          validator: Validators.validateUsername,
        ),
        WidgetTextField(
          controller: emailController,
          hintText: 'Enter email',
          validator: Validators.validateEmail,
          maxLength: 50,
        ),
        WidgetTextField(
          controller: phoneNumberController,
          hintText: 'Enter phone number',
          validator: Validators.validatePhoneNumber,
          keyboardType: TextInputType.numberWithOptions(),
        ),
        WidgetTextField(
          controller: passwordController,
          hintText: 'Enter password',
          obscureText: true,
          focusNode: _passwordFocus,
          onChanged: (val) => setState(() => _password = val),
        ),
        if ((_passwordFocused || _password.isNotEmpty) &&
            !(PasswordStrengthIndicator.isStrong(_password) &&
                _confirmFocused)) ...[
          PasswordStrengthIndicator(password: _password),
        ],
        WidgetTextField(
          controller: confirmPassController,
          hintText: 'Confirm password',
          obscureText: true,
          focusNode: _confirmFocus,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please confirm your password.';
            }
            if (value != passwordController.text) {
              return 'Passwords do not match.';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildTermsAndAgreement() {
    return TermsAndAgreement(
      onChanged: (val) => setState(() => _termsAccepted = val),
    );
  }

  Widget _buildButton(BuildContext context) {
    return Column(
      children: [
        WidgetButton(
          text: _isSending ? 'Sending code...' : 'Continue',
          onPressed:
              (!PasswordStrengthIndicator.isStrong(_password) ||
                  _isSending ||
                  !_termsAccepted)
              ? null
              : () async {
                  if (_formKey.currentState!.validate()) {
                    setState(() => _isSending = true);
                    try {
                      // Check if email already exists before sending OTP
                      try {
                        await FirebaseAuth.instance
                            .createUserWithEmailAndPassword(
                              email: emailController.text.trim(),
                              password: '___check___',
                            );
                        // If it somehow succeeds, delete immediately (shouldn't happen with dummy password)
                        await FirebaseAuth.instance.currentUser?.delete();
                      } on FirebaseAuthException catch (e) {
                        if (e.code == 'email-already-in-use') {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  "This email is already registered. Please sign in instead.",
                                ),
                              ),
                            );
                          }
                          setState(() => _isSending = false);
                          return;
                        }
                        // Other errors (weak-password etc.) are fine — email is available
                      }

                      final callable = FirebaseFunctions.instance.httpsCallable(
                        'sendOtp',
                      );
                      await callable.call({
                        'email': emailController.text.trim(),
                      });
                      if (!mounted) return;
                      context.navigateTo(
                        OtpScreen(
                          email: emailController.text.trim(),
                          password: passwordController.text.trim(),
                          username: usernameController.text.trim(),
                          phoneNumber: phoneNumberController.text.trim(),
                        ),
                      );
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text("Failed to send code. Try again."),
                          ),
                        );
                      }
                    } finally {
                      if (mounted) setState(() => _isSending = false);
                    }
                  }
                },
          color: AppColors.primary,
        ),
        SizedBox(height: 8.h),
      ],
    );
  }
}
