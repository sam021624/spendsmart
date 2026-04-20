import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/currency_input_formatter.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
import 'package:spendsmart/models/user_model.dart';
import 'package:spendsmart/services/envelope_service.dart';
import 'package:spendsmart/views/home/navigation_screen.dart';

class MonthlyIncomeScreen extends StatefulWidget {
  final String uid;
  final List<Map<String, dynamic>> selectedTemplates;

  const MonthlyIncomeScreen({
    super.key,
    required this.uid,
    required this.selectedTemplates,
  });

  @override
  State<MonthlyIncomeScreen> createState() => _MonthlyIncomeScreenState();
}

class _MonthlyIncomeScreenState extends State<MonthlyIncomeScreen> {
  final TextEditingController _incomeController = TextEditingController();
  PayFrequency _frequency = PayFrequency.monthly;
  bool _isSaving = false;

  @override
  void dispose() {
    _incomeController.dispose();
    super.dispose();
  }

  Future<void> _handleFinish() async {
    final perPeriod = CurrencyInputFormatter.parse(_incomeController.text);
    if (perPeriod <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter a valid income amount.")),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.uid)
          .update({
            'incomePerPeriod': perPeriod,
            'payFrequency': _frequency.name,
            'monthlyIncome': 0.0, // starts at 0, user deposits on payday
          });

      final service = EnvelopeService(widget.uid);
      for (final template in widget.selectedTemplates) {
        await service.addEnvelope(
          name: template['name'] as String,
          amount: 0,
          type: 'spending',
          category: template['category'] as String? ?? 'Needs',
        );
      }

      if (mounted) context.pushAndClear(const NavigationScreen());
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
    final perPeriod = CurrencyInputFormatter.parse(_incomeController.text);
    final showHint = perPeriod > 0;

    return Scaffold(
      appBar: AppBar(forceMaterialTransparency: true),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WidgetText(
                text: "What's your income?",
                fontSize: 22.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 4.h),
              WidgetText(
                text:
                    "SpendSmart will normalize your income to monthly for budgeting.",
                fontSize: 12.sp,
                textColor: Colors.grey,
              ),
              SizedBox(height: 24.h),

              // Frequency selector
              WidgetText(
                text: "How often do you get paid?",
                fontSize: 13.sp,
                fontWeight: FontWeight.w600,
              ),
              SizedBox(height: 8.h),
              ...PayFrequency.values.map((freq) => _buildFrequencyTile(freq)),

              SizedBox(height: 20.h),
              WidgetTextField(
                controller: _incomeController,
                hintText: "Income per ${_frequencyHint(_frequency)}",
                keyboardType: TextInputType.number,
                iconData: Ionicons.cash_outline,
                prefixText: "₱ ",
                inputFormatters: [CurrencyInputFormatter()],
                onChanged: (_) => setState(() {}),
              ),

              if (showHint) ...[
                SizedBox(height: 12.h),
                Container(
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Ionicons.information_circle_outline,
                        color: AppColors.primary,
                        size: 16.sp,
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: WidgetText(
                          text:
                              "On payday, tap + Deposit and add \u20b1${perPeriod.toStringAsFixed(2)} to your balance.",
                          fontSize: 12.sp,
                          textColor: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (widget.selectedTemplates.isNotEmpty) ...[
                SizedBox(height: 20.h),
                WidgetText(
                  text: "Envelopes to be created:",
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                ),
                SizedBox(height: 8.h),
                Wrap(
                  spacing: 8.w,
                  runSpacing: 6.h,
                  children: widget.selectedTemplates.map((t) {
                    return Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10.w,
                        vertical: 4.h,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.3),
                        ),
                      ),
                      child: WidgetText(
                        text: "${t['emoji'] ?? '📦'} ${t['name']}",
                        fontSize: 11.sp,
                        textColor: AppColors.primary,
                      ),
                    );
                  }).toList(),
                ),
              ],

              const Spacer(),
              WidgetButton(
                text: _isSaving ? "Setting up..." : "Let's go!",
                onPressed: _isSaving ? null : _handleFinish,
              ),
              SizedBox(height: 8.h),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFrequencyTile(PayFrequency freq) {
    final selected = _frequency == freq;
    return GestureDetector(
      onTap: () => setState(() => _frequency = freq),
      child: Container(
        margin: EdgeInsets.only(bottom: 8.h),
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.1)
              : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: selected ? AppColors.primary : Colors.grey.shade300,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Ionicons.radio_button_on : Ionicons.radio_button_off,
              color: selected ? AppColors.primary : Colors.grey,
              size: 18.sp,
            ),
            SizedBox(width: 12.w),
            WidgetText(
              text: freq.label,
              fontSize: 13.sp,
              textColor: selected ? AppColors.primary : null,
              fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            ),
          ],
        ),
      ),
    );
  }

  String _frequencyHint(PayFrequency freq) {
    switch (freq) {
      case PayFrequency.monthly:
        return 'month';
      case PayFrequency.semiMonthly:
        return 'pay period (15th & 30th)';
      case PayFrequency.weekly:
        return 'week';
    }
  }
}
