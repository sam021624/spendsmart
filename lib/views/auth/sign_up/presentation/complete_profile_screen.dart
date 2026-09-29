import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/helper/validators.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/services/tutorial_coach_service.dart';
import 'package:spendsmart/views/onboarding/subscription_info_screen.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';

class CompleteProfileScreen extends StatefulWidget {
  final String uid;
  final String prefillUsername;

  const CompleteProfileScreen({
    super.key,
    required this.uid,
    required this.prefillUsername,
  });

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  late final TextEditingController _usernameController;
  final TextEditingController _phoneController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final GlobalKey _profileFieldsTutorialKey = GlobalKey();
  final GlobalKey _continueTutorialKey = GlobalKey();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(
      text: Validators.normalizeGoogleUsername(widget.prefillUsername),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _showTutorial());
  }

  Future<void> _showTutorial() async {
    await TutorialCoachService.showOnce(
      context: context,
      tutorialId: 'complete_profile',
      userId: widget.uid,
      steps: [
        CoachMarkStep(
          id: 'profile_fields',
          targetKey: _profileFieldsTutorialKey,
          title: 'Complete your profile',
          description:
              'Confirm your username and phone number so your account setup can be resumed safely on any device.',
        ),
        CoachMarkStep(
          id: 'continue',
          targetKey: _continueTutorialKey,
          title: 'Continue setup',
          description:
              'Save these details and continue to wallets and budget envelopes.',
          align: ContentAlign.top,
        ),
      ],
    );
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _handleContinue() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.uid)
          .update({
            'username': _usernameController.text.trim(),
            'phoneNumber': _phoneController.text.trim(),
            'onboardingCompleted': false,
          });

      if (mounted) {
        context.pushAndClear(const SubscriptionInfoScreen());
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(forceMaterialTransparency: true),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.w),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WidgetText(
                  text: "Complete your profile",
                  fontSize: 22.sp,
                  fontWeight: FontWeight.bold,
                ),
                SizedBox(height: 4.h),
                WidgetText(
                  text: "Just a couple more details to get you started.",
                  fontSize: 12.sp,
                  textColor: Colors.grey,
                ),
                SizedBox(height: 32.h),
                Column(
                  key: _profileFieldsTutorialKey,
                  children: [
                    WidgetTextField(
                      controller: _usernameController,
                      hintText: "Username",
                      iconData: Ionicons.person_outline,
                      validator: Validators.validateUsername,
                    ),
                    SizedBox(height: 8.h),
                    WidgetTextField(
                      controller: _phoneController,
                      hintText: "Phone number",
                      iconData: Ionicons.call_outline,
                      keyboardType: TextInputType.phone,
                      validator: (val) => val == null || val.isEmpty
                          ? "Phone number is required."
                          : null,
                    ),
                  ],
                ),
                const Spacer(),
                WidgetButton(
                  key: _continueTutorialKey,
                  text: _isSaving ? "Saving..." : "Continue",
                  onPressed: _isSaving ? null : _handleContinue,
                ),
                SizedBox(height: 8.h),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
