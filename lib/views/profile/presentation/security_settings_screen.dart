import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/helper/validators.dart';
import 'package:spendsmart/services/biometric_service.dart';

class SecuritySettingsScreen extends ConsumerStatefulWidget {
  const SecuritySettingsScreen({super.key});

  @override
  ConsumerState<SecuritySettingsScreen> createState() =>
      _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState
    extends ConsumerState<SecuritySettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _oldPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isLoading = false;
  bool _biometricsEnabled = false;
  bool _biometricsAvailable = false;

  @override
  void initState() {
    super.initState();
    _loadBiometricState();
  }

  Future<void> _loadBiometricState() async {
    final available = await BiometricService.isAvailable();
    final enabled = await BiometricService.isEnabled();
    if (mounted) {
      setState(() {
        _biometricsAvailable = available;
        _biometricsEnabled = enabled;
      });
    }
  }

  Future<void> _toggleBiometrics(bool value) async {
    if (value) {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final available = await BiometricService.isAvailable();
      if (!available) {
        if (mounted) {
          WidgetSnackbar.showError(
            context: context,
            message: "Biometrics not available on this device.",
          );
        }
        return;
      }
      final authenticated = await BiometricService.authenticate();
      if (!authenticated) {
        if (mounted) {
          WidgetSnackbar.showError(
            context: context,
            message: "Biometric authentication failed.",
          );
        }
        return;
      }
      final password = await _promptPassword();
      if (password == null || password.isEmpty) return;

      try {
        final credential = EmailAuthProvider.credential(
          email: user.email!,
          password: password,
        );
        await user.reauthenticateWithCredential(credential);
      } on FirebaseAuthException {
        if (mounted) {
          WidgetSnackbar.showError(
            context: context,
            message: "Incorrect password. Biometrics not enabled.",
          );
        }
        return;
      }

      await BiometricService.enable(email: user.email!, password: password);
      if (mounted) {
        setState(() => _biometricsEnabled = true);
        WidgetSnackbar.showSuccess(
          context: context,
          message: "Biometric login enabled.",
        );
      }
    } else {
      await BiometricService.disable();
      if (mounted) {
        setState(() => _biometricsEnabled = false);
        WidgetSnackbar.showSuccess(
          context: context,
          message: "Biometric login disabled.",
        );
      }
    }
  }

  Future<String?> _promptPassword() async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Confirm Password"),
        content: TextField(
          controller: controller,
          obscureText: true,
          decoration: const InputDecoration(
            hintText: "Enter your current password",
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text("Confirm"),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.email == null) throw Exception("Not logged in.");

      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: _oldPasswordController.text,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(_newPasswordController.text);

      if (mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          title: "Success",
          message: "Your password has been updated.",
        );
        Navigator.pop(context);
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        final code = e.code;
        final message =
            (code == 'wrong-password' || code == 'invalid-credential')
            ? "The current password you entered is incorrect. Please try again."
            : code == 'weak-password'
            ? "Your new password is too weak. Use at least 8 characters with a mix of letters and numbers."
            : code == 'requires-recent-login'
            ? "For security reasons, please log out and log back in before changing your password."
            : code == 'too-many-requests'
            ? "Too many failed attempts. Please wait a moment before trying again."
            : e.message ?? "Something went wrong. Please try again.";
        WidgetSnackbar.showError(context: context, message: message);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const WidgetText(text: "Security", fontWeight: FontWeight.bold),
        forceMaterialTransparency: true,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(12.w),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8.h,
            children: [
              WidgetText(
                text: "Change Password",
                fontSize: 16.sp,
                fontWeight: FontWeight.bold,
              ),
              WidgetText(
                text:
                    "Ensure your new password is at least 8 characters long for better security.",
                fontSize: 10.sp,
                textColor: Colors.grey,
              ),
              if (_biometricsAvailable) ...[
                const Divider(),
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  child: SwitchListTile(
                    secondary: Icon(
                      Ionicons.finger_print_outline,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    title: WidgetText(
                      text: "Biometric Login",
                      fontWeight: FontWeight.w600,
                      fontSize: 14.sp,
                    ),
                    subtitle: WidgetText(
                      text: "Use fingerprint or Face ID to sign in.",
                      fontSize: 11.sp,
                      textColor: Colors.grey,
                    ),
                    value: _biometricsEnabled,
                    activeThumbColor: AppColors.white,
                    onChanged: _toggleBiometrics,
                  ),
                ),
                const Divider(),
              ] else
                const Divider(),
              WidgetTextField(
                controller: _oldPasswordController,
                hintText: "Current Password",
                obscureText: true,
                iconData: Ionicons.lock_closed_outline,
                validator: Validators.validatePassword,
              ),
              const Divider(),
              WidgetTextField(
                controller: _newPasswordController,
                hintText: "New Password",
                obscureText: true,
                iconData: Ionicons.key_outline,
                validator: Validators.validatePassword,
              ),
              WidgetTextField(
                controller: _confirmPasswordController,
                hintText: "Confirm New Password",
                obscureText: true,
                iconData: Ionicons.checkmark_circle_outline,
                validator: (val) {
                  if (val != _newPasswordController.text) {
                    return "Passwords don't match";
                  }
                  return null;
                },
              ),
              WidgetButton(
                text: _isLoading ? "Updating..." : "Update Password",
                onPressed: _isLoading ? null : _updatePassword,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
