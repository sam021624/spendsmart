import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';

class PasswordStrengthIndicator extends StatelessWidget {
  final String password;

  const PasswordStrengthIndicator({super.key, required this.password});

  static bool isStrong(String password) =>
      password.length >= 12 &&
      password.contains(RegExp(r'[A-Z]')) &&
      password.contains(RegExp(r'[a-z]')) &&
      password.contains(RegExp(r'[!@#\$%^&*(),.?":{}|<>]'));

  @override
  Widget build(BuildContext context) {
    final checks = [
      (label: 'At least 12 characters', met: password.length >= 12),
      (
        label: 'Uppercase letter (A-Z)',
        met: password.contains(RegExp(r'[A-Z]')),
      ),
      (
        label: 'Lowercase letter (a-z)',
        met: password.contains(RegExp(r'[a-z]')),
      ),
      (
        label: 'Special character (!@#\$...)',
        met: password.contains(RegExp(r'[!@#\$%^&*(),.?":{}|<>]')),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: checks.map((c) => _buildRow(c.label, c.met)).toList(),
    );
  }

  Widget _buildRow(String label, bool met) {
    return Padding(
      padding: EdgeInsets.only(bottom: 4.h),
      child: Row(
        children: [
          Icon(
            met ? Ionicons.checkmark_circle : Ionicons.ellipse_outline,
            size: 14.sp,
            color: met ? Colors.green : Colors.grey,
          ),
          SizedBox(width: 6.w),
          WidgetText(
            text: label,
            fontSize: 11.sp,
            textColor: met ? Colors.green : Colors.grey,
          ),
        ],
      ),
    );
  }
}
