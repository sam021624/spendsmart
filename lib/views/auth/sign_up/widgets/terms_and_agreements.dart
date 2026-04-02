import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:spendsmart/common/constants/app_colors.dart';

class TermsAndAgreement extends StatefulWidget {
  const TermsAndAgreement({super.key});

  @override
  State<TermsAndAgreement> createState() => _TermsAndAgreementState();
}

class _TermsAndAgreementState extends State<TermsAndAgreement> {
  bool isChecked = false;

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).colorScheme.onSurface;
    final double textFieldWidth = MediaQuery.of(context).size.width - 70;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          value: isChecked,
          onChanged: (bool? value) {
            setState(() => isChecked = value ?? false);
          },
        ),
        SizedBox(
          width: textFieldWidth - 45,
          child: RichText(
            text: TextSpan(
              style: TextStyle(
                fontSize: 12,
                color: textColor,
                fontFamily: 'Poppins',
              ),
              children: [
                const TextSpan(
                  text:
                      'By checking this box, I confirm that I am at least 18 years old to use SpendSmart in accordance with its ',
                ),
                TextSpan(
                  text: 'Terms of Service',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Poppins',
                  ),
                  recognizer: TapGestureRecognizer()..onTap = () {},
                ),
                const TextSpan(text: ' and '),
                TextSpan(
                  text: 'Privacy Policy.',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Poppins',
                  ),
                  recognizer: TapGestureRecognizer()..onTap = () {},
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
