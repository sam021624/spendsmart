import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/common/widgets/widget_text_field.dart';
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
  bool _isSaving = false;

  @override
  void dispose() {
    _incomeController.dispose();
    super.dispose();
  }

  Future<void> _handleFinish() async {
    final income = double.tryParse(_incomeController.text.trim()) ?? 0.0;
    if (income <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter a valid monthly income.")),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      // Save monthly income
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.uid)
          .update({'monthlyIncome': income});

      // Create selected envelopes (unallocated — user sets budget on home screen)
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
    return Scaffold(
      appBar: AppBar(forceMaterialTransparency: true),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WidgetText(
                text: "What's your monthly income?",
                fontSize: 22.sp,
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 4.h),
              WidgetText(
                text:
                    "This helps SpendSmart calculate how much you have to allocate across your envelopes.",
                fontSize: 12.sp,
                textColor: Colors.grey,
              ),
              SizedBox(height: 32.h),
              WidgetTextField(
                controller: _incomeController,
                hintText: "e.g. 25000",
                keyboardType: TextInputType.number,
                iconData: Ionicons.cash_outline,
              ),
              if (widget.selectedTemplates.isNotEmpty) ...[
                SizedBox(height: 24.h),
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
}
