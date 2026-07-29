import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/providers/auth_provider.dart';

class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reviewController = TextEditingController();
  var _rating = 0;
  var _isLoading = true;
  var _isSubmitting = false;
  var _hasExistingReview = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadReview());
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _loadReview() async {
    final user = ref.read(authStateProvider).value;
    if (user == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('app_reviews')
          .doc(user.uid)
          .get();

      if (snapshot.exists && mounted) {
        final data = snapshot.data()!;
        final savedRating = (data['rating'] as num?)?.toInt() ?? 0;
        setState(() {
          _rating = savedRating.clamp(0, 5);
          _reviewController.text = (data['review'] as String? ?? '').trim();
          _hasExistingReview = true;
        });
      }
    } catch (_) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: 'Could not load your review. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveReview() async {
    if (_rating == 0) {
      WidgetSnackbar.showError(
        context: context,
        message: 'Select a star rating.',
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    final user = ref.read(authStateProvider).value;
    if (user == null) {
      WidgetSnackbar.showError(
        context: context,
        message: 'Please sign in again to submit a review.',
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await FirebaseFirestore.instance
          .collection('app_reviews')
          .doc(user.uid)
          .set({
            'userId': user.uid,
            'rating': _rating,
            'review': _reviewController.text.trim(),
            'updatedAt': FieldValue.serverTimestamp(),
            if (!_hasExistingReview) 'createdAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

      if (mounted) {
        setState(() => _hasExistingReview = true);
        WidgetSnackbar.showSuccess(
          context: context,
          message: 'Thanks for reviewing SpendSmart!',
        );
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: 'Could not save your review. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: const WidgetText(
          text: 'Rate SpendSmart',
          fontWeight: FontWeight.bold,
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: EdgeInsets.all(20.w),
            children: [
              Center(
                child: Container(
                  width: 96.w,
                  height: 96.w,
                  padding: EdgeInsets.all(14.w),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Image.asset(
                    'assets/icons/app_logo_nobg.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Ionicons.wallet_outline,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              Center(
                child: WidgetText(
                  text: 'How is SpendSmart working for you?',
                  textAlign: TextAlign.center,
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 6.h),
              Center(
                child: WidgetText(
                  text: 'Your feedback helps us make budgeting better.',
                  textAlign: TextAlign.center,
                  fontSize: 12.sp,
                  textColor: Colors.grey,
                ),
              ),
              SizedBox(height: 28.h),
              WidgetText(
                text: 'YOUR RATING',
                fontSize: 12.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 8.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final rating = index + 1;
                  return IconButton(
                    tooltip: '$rating star${rating == 1 ? '' : 's'}',
                    onPressed: _isSubmitting
                        ? null
                        : () => setState(() => _rating = rating),
                    icon: Icon(
                      rating <= _rating ? Ionicons.star : Ionicons.star_outline,
                      color: Colors.amber,
                      size: 34.sp,
                    ),
                  );
                }),
              ),
              Center(
                child: WidgetText(
                  text: _rating == 0
                      ? 'Select a rating'
                      : '$_rating out of 5 stars',
                  fontSize: 12.sp,
                  textColor: _rating == 0 ? Colors.grey : Colors.amber.shade700,
                ),
              ),
              SizedBox(height: 24.h),
              WidgetText(
                text: 'YOUR REVIEW',
                fontSize: 12.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 8.h),
              TextFormField(
                controller: _reviewController,
                minLines: 4,
                maxLines: 6,
                maxLength: 500,
                enabled: !_isSubmitting,
                decoration: InputDecoration(
                  hintText: 'Tell us what you like or what we can improve.',
                  hintStyle: TextStyle(color: Colors.grey, fontSize: 14.sp),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                    borderSide: const BorderSide(color: AppColors.primary),
                  ),
                ),
                validator: (value) {
                  final review = value?.trim() ?? '';
                  if (review.isEmpty) {
                    return 'Please write a short review.';
                  }
                  if (review.length < 5) {
                    return 'Review must be at least 5 characters.';
                  }
                  return null;
                },
              ),
              SizedBox(height: 16.h),
              WidgetButton(
                text: _hasExistingReview ? 'Update Review' : 'Submit Review',
                onPressed: _isSubmitting ? null : _saveReview,
                icon: const Icon(Ionicons.send_outline, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
