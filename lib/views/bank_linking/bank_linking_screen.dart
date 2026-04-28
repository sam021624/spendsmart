import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/constants/app_sizes.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/services/bank_linking_service.dart';
import 'package:spendsmart/views/bank_linking/widgets/bank_login_webview.dart';

class BankLinkingScreen extends ConsumerStatefulWidget {
  const BankLinkingScreen({super.key});

  @override
  ConsumerState<BankLinkingScreen> createState() => _BankLinkingScreenState();
}

class _BankLinkingScreenState extends ConsumerState<BankLinkingScreen> {
  bool _isLoading = false;

  // Brankas supported banks in Philippines
  final List<Map<String, String>> _banks = [
    {
      'code': 'DUMMY_BANK_PERSONAL',
      'name': 'Brankas Test Bank (Sandbox)',
      'icon': '🧪',
    },
    {'code': 'BDO_PERSONAL', 'name': 'BDO Unibank', 'icon': '🏦'},
    {'code': 'BPI_PERSONAL', 'name': 'BPI', 'icon': '🏦'},
    {'code': 'METROBANK_PERSONAL', 'name': 'Metrobank', 'icon': '🏦'},
    {'code': 'UNIONBANK_PERSONAL', 'name': 'UnionBank', 'icon': '🏦'},
    {'code': 'RCBC_PERSONAL', 'name': 'RCBC', 'icon': '🏦'},
  ];

  Future<void> _handleBankSelection(String bankCode) async {
    setState(() => _isLoading = true);

    try {
      final bankLinkingService = ref.read(bankLinkingServiceProvider);
      final result = await bankLinkingService.initiateBankLinking(bankCode);

      if (mounted) {
        final loginUrl = result['loginUrl'] as String;
        final referenceId = result['referenceId'] as String;

        // Navigate to WebView for OAuth flow
        if (mounted) {
          final success = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (context) => BankLoginWebView(
                loginUrl: loginUrl,
                referenceId: referenceId,
              ),
            ),
          );

          if (success == true && mounted) {
            WidgetSnackbar.showSuccess(
              context: context,
              message: "Bank account linked successfully!",
            );
            Navigator.pop(context, true);
          }
        }
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: "Failed to link bank account: $e",
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const WidgetText(
          text: "Link Bank Account",
          fontWeight: FontWeight.bold,
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(AppSizes.defaultPaddingh),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      spacing: 8.w,
                      children: [
                        Icon(
                          Ionicons.shield_checkmark_outline,
                          color: AppColors.primary,
                          size: 20.sp,
                        ),
                        Expanded(
                          child: WidgetText(
                            text: "Secure Bank Connection",
                            fontSize: 14.sp,
                            fontWeight: FontWeight.bold,
                            textColor: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    WidgetText(
                      text:
                          "Connect your bank account to automatically sync transactions and balance.",
                      fontSize: 12.sp,
                      textColor: Colors.grey,
                    ),
                  ],
                ),
              ),
              SizedBox(height: 24.h),

              // Banks list
              const WidgetText(
                text: "Select Your Bank",
                fontWeight: FontWeight.bold,
              ),
              SizedBox(height: 12.h),
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _banks.length,
                separatorBuilder: (_, __) => SizedBox(height: 8.h),
                itemBuilder: (context, index) {
                  final bank = _banks[index];
                  return _buildBankTile(
                    bankCode: bank['code']!,
                    bankName: bank['name']!,
                    icon: bank['icon']!,
                    onTap: _isLoading
                        ? null
                        : () => _handleBankSelection(bank['code']!),
                  );
                },
              ),
              SizedBox(height: 24.h),

              // Info section
              Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WidgetText(
                      text: "How it works",
                      fontSize: 12.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    SizedBox(height: 8.h),
                    _buildInfoItem(
                      "1. Select your bank",
                      "Choose from supported banks",
                    ),
                    SizedBox(height: 6.h),
                    _buildInfoItem(
                      "2. Authenticate",
                      "Log in securely with your bank credentials",
                    ),
                    SizedBox(height: 6.h),
                    _buildInfoItem(
                      "3. Authorize",
                      "Grant SpendSmart permission to access your data",
                    ),
                    SizedBox(height: 6.h),
                    _buildInfoItem(
                      "4. Sync",
                      "Your transactions sync automatically",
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

  Widget _buildBankTile({
    required String bankCode,
    required String bankName,
    required String icon,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12.r),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
            borderRadius: BorderRadius.circular(12.r),
          ),
          child: Row(
            spacing: 12.w,
            children: [
              Text(icon, style: TextStyle(fontSize: 24.sp)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WidgetText(
                      text: bankName,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    WidgetText(
                      text: "Code: $bankCode",
                      fontSize: 10.sp,
                      textColor: Colors.grey,
                    ),
                  ],
                ),
              ),
              if (_isLoading)
                SizedBox(
                  width: 20.w,
                  height: 20.w,
                  child: const CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(Icons.chevron_right, color: Colors.grey, size: 20.sp),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoItem(String title, String subtitle) {
    return Row(
      spacing: 8.w,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: 2.h),
          child: Container(
            width: 4.w,
            height: 4.w,
            decoration: const BoxDecoration(
              color: Colors.blue,
              shape: BoxShape.circle,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WidgetText(
                text: title,
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
              ),
              WidgetText(
                text: subtitle,
                fontSize: 10.sp,
                textColor: Colors.grey,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
