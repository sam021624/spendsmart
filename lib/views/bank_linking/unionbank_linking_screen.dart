import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ionicons/ionicons.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/services/unionbank_service.dart';
import 'package:spendsmart/views/bank_linking/widgets/bank_login_webview.dart';

/// Screen for linking a UnionBank account via their OAuth2 flow.
class UnionBankLinkingScreen extends ConsumerStatefulWidget {
  const UnionBankLinkingScreen({super.key});

  @override
  ConsumerState<UnionBankLinkingScreen> createState() =>
      _UnionBankLinkingScreenState();
}

class _UnionBankLinkingScreenState
    extends ConsumerState<UnionBankLinkingScreen> {
  bool _isLoading = false;

  Future<void> _handleLinkAccount() async {
    setState(() => _isLoading = true);

    try {
      final ubpService = ref.read(unionBankServiceProvider);
      final result = await ubpService.initiateLinking();

      if (!mounted) return;

      final loginUrl = result['loginUrl'] as String?;
      if (loginUrl == null || loginUrl.isEmpty) {
        WidgetSnackbar.showError(
          context: context,
          message: "Failed to get UnionBank login URL.",
        );
        return;
      }

      // Navigate to WebView for UnionBank Online Login
      final callbackCode = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (context) => BankLoginWebView(
            loginUrl: loginUrl,
            referenceId: result['referenceId'] as String? ?? '',
          ),
        ),
      );

      if (callbackCode != null && callbackCode.isNotEmpty && mounted) {
        setState(() => _isLoading = true);

        // Exchange the code for access token and link account
        final linkResult = await ubpService.completeLinking(callbackCode);

        if (mounted) {
          if (linkResult['success'] == true) {
            WidgetSnackbar.showSuccess(
              context: context,
              message: "UnionBank account linked successfully!",
            );
            Navigator.pop(context, true);
          } else {
            WidgetSnackbar.showError(
              context: context,
              message: "Failed to complete UnionBank linking.",
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(
          context: context,
          message: "Failed to link UnionBank account: $e",
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const WidgetText(
          text: 'Link UnionBank',
          fontWeight: FontWeight.w600,
        ),
      ),
      body: Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(height: 40.h),
            Icon(
              Ionicons.business_outline,
              size: 64.sp,
              color: const Color(0xFF0D47A1),
            ),
            SizedBox(height: 24.h),
            WidgetText(
              text: 'Connect your UnionBank account',
              fontSize: 20.sp,
              fontWeight: FontWeight.w600,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 12.h),
            WidgetText(
              text:
                  'You will be redirected to UnionBank Online to securely log in and authorize access to your account.',
              fontSize: 14.sp,
              textColor: Colors.grey,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 16.h),
            // Feature list
            _buildFeatureItem(
              Ionicons.wallet_outline,
              'View your balance in real-time',
            ),
            _buildFeatureItem(
              Ionicons.list_outline,
              'See your transaction history',
            ),
            _buildFeatureItem(
              Ionicons.swap_horizontal_outline,
              'Transfer funds (UBP, InstaPay, PESONet)',
            ),
            const Spacer(),
            // Link button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _handleLinkAccount,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D47A1),
                  padding: EdgeInsets.symmetric(vertical: 16.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
                child: _isLoading
                    ? SizedBox(
                        width: 20.w,
                        height: 20.h,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : WidgetText(
                        text: 'Connect UnionBank Account',
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        textColor: Colors.white,
                      ),
              ),
            ),
            SizedBox(height: 24.h),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureItem(IconData icon, String text) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8.h),
      child: Row(
        children: [
          Icon(icon, size: 20.sp, color: const Color(0xFF0D47A1)),
          SizedBox(width: 12.w),
          Expanded(
            child: WidgetText(
              text: text,
              fontSize: 14.sp,
            ),
          ),
        ],
      ),
    );
  }
}
