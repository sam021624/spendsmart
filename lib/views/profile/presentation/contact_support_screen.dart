import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/providers/auth_provider.dart';

class ContactSupportScreen extends ConsumerStatefulWidget {
  const ContactSupportScreen({super.key});

  @override
  ConsumerState<ContactSupportScreen> createState() =>
      _ContactSupportScreenState();
}

class _ContactSupportScreenState extends ConsumerState<ContactSupportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _messageController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    // Pre-fill with user data if available
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final userData = ref.read(userDataProvider).value;
      if (userData != null) {
        _nameController.text = userData.username;
        _emailController.text = userData.email;
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submitMessage() async {
    if (!_formKey.currentState!.validate()) return;

    final authUser = ref.read(authStateProvider).value;
    final userData = ref.read(userDataProvider).value;
    final userEmail = userData?.email.trim().isNotEmpty == true
        ? userData!.email.trim()
        : authUser?.email?.trim() ?? _emailController.text.trim();
    final fullName = userData?.username.trim().isNotEmpty == true
        ? userData!.username.trim()
        : _nameController.text.trim();
    final message = _messageController.text.trim();

    if (userEmail.isEmpty) {
      WidgetSnackbar.showError(
        context: context,
        message: 'Your account email is unavailable. Please sign in again.',
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      await FirebaseFirestore.instance.collection('support_concerns').add({
        'userEmail': userEmail,
        'subject': 'Contact from ${fullName.isEmpty ? 'User' : fullName}',
        'messages': [
          {'sender': 'user', 'text': message, 'timestamp': Timestamp.now()},
        ],
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        if (authUser != null) 'userId': authUser.uid,
      });

      if (mounted) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: 'Message sent! We\'ll get back to you within 24 hours.',
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: 'Failed to send message. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const WidgetText(
          text: "Contact Support",
          fontWeight: FontWeight.bold,
        ),
        forceMaterialTransparency: true,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(20.w),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Center(
                child: Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Ionicons.mail_outline,
                    size: 36.sp,
                    color: AppColors.primary,
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              Center(
                child: WidgetText(
                  text: 'Send us a message',
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 4.h),
              Center(
                child: WidgetText(
                  text: 'We typically respond within 24 hours.',
                  fontSize: 12.sp,
                  textColor: Colors.grey,
                ),
              ),
              SizedBox(height: 28.h),

              // Full Name
              WidgetText(
                text: 'FULL NAME',
                fontSize: 12.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 8.h),
              WidgetTextField(
                controller: _nameController,
                hintText: 'Your full name',
                iconData: Ionicons.person_outline,
                enabled: false,
              ),
              SizedBox(height: 16.h),

              // Email
              WidgetText(
                text: 'EMAIL ADDRESS',
                fontSize: 12.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 8.h),
              WidgetTextField(
                controller: _emailController,
                hintText: 'your@email.com',
                iconData: Ionicons.mail_outline,
                keyboardType: TextInputType.emailAddress,
                enabled: false,
              ),
              SizedBox(height: 16.h),

              // Message
              WidgetText(
                text: 'MESSAGE',
                fontSize: 12.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 8.h),
              TextFormField(
                controller: _messageController,
                maxLines: 5,
                maxLength: 500,
                decoration: InputDecoration(
                  hintText: 'How can we help you?',
                  hintStyle: TextStyle(color: Colors.grey, fontSize: 14.sp),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                    borderSide: const BorderSide(color: AppColors.primary),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please describe your issue.';
                  }
                  if (value.trim().length < 10) {
                    return 'Message must be at least 10 characters.';
                  }
                  return null;
                },
              ),
              SizedBox(height: 24.h),

              // Submit button
              WidgetButton(
                text: _isSubmitting ? 'Sending...' : 'Send Message',
                onPressed: _isSubmitting ? null : _submitMessage,
              ),
              SizedBox(height: 12.h),
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Ionicons.time_outline,
                      size: 14.sp,
                      color: Colors.grey,
                    ),
                    SizedBox(width: 6.w),
                    WidgetText(
                      text: 'We typically respond within 24 hours.',
                      fontSize: 11.sp,
                      textColor: Colors.grey,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
