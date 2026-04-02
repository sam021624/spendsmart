import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/helper/validators.dart';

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
