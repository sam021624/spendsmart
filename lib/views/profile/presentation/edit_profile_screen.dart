import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/providers/profile_edit_provider.dart';
import 'package:spendsmart/services/image_service.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _usernameController;
  late final TextEditingController _phoneController;
  bool _initialized = false;
  bool _isUploadingImage = false;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController();
    _phoneController = TextEditingController();

    // Defer initialization to after build completes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeFields();
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _initializeFields() {
    if (_initialized) return;
    final user = ref.read(userDataProvider).value;
    if (user != null) {
      _usernameController.text = user.username;
      _phoneController.text = user.phoneNumber;

      final notifier = ref.read(profileEditProvider.notifier);
      notifier.setUsername(_usernameController.text);
      notifier.setPhoneNumber(_phoneController.text);
      _initialized = true;
    }
  }

  void _handleSubmit() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final notifier = ref.read(profileEditProvider.notifier);
    notifier.submit(uid);
  }

  Future<void> _handleChangeProfilePicture() async {
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const WidgetText(
                text: "Change Profile Picture",
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 8.h),
              ListTile(
                leading: const Icon(
                  Ionicons.camera_outline,
                  color: AppColors.primary,
                ),
                title: const WidgetText(text: "Take Photo"),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(
                  Ionicons.image_outline,
                  color: AppColors.primary,
                ),
                title: const WidgetText(text: "Choose from Gallery"),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;
    setState(() => _isUploadingImage = true);

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final imageService = ref.read(imageServiceProvider);
      final File? imageFile = await imageService.pickImage(source);
      if (imageFile != null) {
        final url = await imageService.uploadAndSyncProfilePicture(
          uid: uid,
          imageFile: imageFile,
        );
        if (mounted && url != null) {
          WidgetSnackbar.showSuccess(
            context: context,
            message: "Profile picture updated!",
          );
        } else if (mounted && url == null) {
          WidgetSnackbar.showError(
            context: context,
            message: "Failed to upload image. Please try again.",
          );
        }
      }
    }
    if (mounted) setState(() => _isUploadingImage = false);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(profileEditProvider);
    final userAsync = ref.watch(userDataProvider);

    // Initialize fields when data arrives (deferred to avoid modifying provider during build)
    if (!_initialized) {
      final user = userAsync.value;
      if (user != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _initializeFields();
        });
      }
    }

    // Listen for success/error state changes
    ref.listen<ProfileEditState>(profileEditProvider, (previous, next) {
      if (next.isSuccess && !(previous?.isSuccess ?? false)) {
        WidgetSnackbar.showSuccess(
          context: context,
          message: "Profile updated successfully!",
        );
        Navigator.pop(context);
      }

      if (next.generalError != null &&
          next.generalError != previous?.generalError) {
        WidgetSnackbar.showError(
          context: context,
          message: next.generalError!,
        );
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const WidgetText(
          text: "Edit Profile",
          fontWeight: FontWeight.bold,
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: userAsync.when(
          data: (user) => _buildForm(state, user?.profilePicture),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: WidgetText(
              text: "Failed to load profile. Please try again.",
              textColor: Colors.grey,
              fontSize: 14.sp,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(ProfileEditState state, String? profilePicture) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(16.w),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Profile picture
            Center(
              child: GestureDetector(
                onTap: _isUploadingImage ? null : _handleChangeProfilePicture,
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    CircleAvatar(
                      radius: 50.r,
                      backgroundColor:
                          AppColors.primary.withValues(alpha: 0.1),
                      backgroundImage:
                          (profilePicture != null && profilePicture.isNotEmpty)
                              ? NetworkImage(profilePicture)
                              : null,
                      child: _isUploadingImage
                          ? const CircularProgressIndicator(strokeWidth: 2)
                          : (profilePicture == null || profilePicture.isEmpty)
                              ? Icon(Icons.person,
                                  size: 50.sp, color: AppColors.primary)
                              : null,
                    ),
                    if (!_isUploadingImage)
                      CircleAvatar(
                        radius: 14.r,
                        backgroundColor: AppColors.primary,
                        child: Icon(
                          Ionicons.camera,
                          size: 14.sp,
                          color: Colors.white,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 24.h),
            // Username field
            WidgetText(
              text: "Username",
              fontSize: 12.sp,
              fontWeight: FontWeight.bold,
            ),
            SizedBox(height: 8.h),
            TextFormField(
              controller: _usernameController,
              decoration: InputDecoration(
                hintText: "Enter your username",
                errorText: state.usernameError,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
              onChanged: (value) {
                ref.read(profileEditProvider.notifier).setUsername(value);
              },
            ),
            SizedBox(height: 20.h),
            // Phone number field
            WidgetText(
              text: "Phone Number",
              fontSize: 12.sp,
              fontWeight: FontWeight.bold,
            ),
            SizedBox(height: 8.h),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                hintText: "e.g. 09123456789",
                errorText: state.phoneError,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
              onChanged: (value) {
                ref.read(profileEditProvider.notifier).setPhoneNumber(value);
              },
            ),
            SizedBox(height: 32.h),
            // Save button
            SizedBox(
              height: 48.h,
              child: ElevatedButton(
                onPressed: state.isLoading ? null : _handleSubmit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                ),
                child: state.isLoading
                    ? SizedBox(
                        height: 20.h,
                        width: 20.w,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : WidgetText(
                        text: "Save Changes",
                        textColor: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14.sp,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
