import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Shows the Terms of Service & Privacy Policy modal from any screen.
void showTermsAndConditionsModal(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
    ),
    builder: (context) => SizedBox(
      height: MediaQuery.of(context).size.height * 0.88,
      child: const TermsModalContent(),
    ),
  );
}

class TermsAndAgreement extends StatefulWidget {
  const TermsAndAgreement({super.key, this.onChanged});

  final ValueChanged<bool>? onChanged;

  @override
  State<TermsAndAgreement> createState() => _TermsAndAgreementState();
}

class _TermsAndAgreementState extends State<TermsAndAgreement> {
  bool isChecked = false;

  void _showTermsModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.88,
        child: const TermsModalContent(),
      ),
    );
  }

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
            widget.onChanged?.call(value ?? false);
            if (value == true) _showTermsModal();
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
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Poppins',
                  ),
                  recognizer: TapGestureRecognizer()..onTap = _showTermsModal,
                ),
                const TextSpan(text: ' and '),
                TextSpan(
                  text: 'Privacy Policy.',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Poppins',
                  ),
                  recognizer: TapGestureRecognizer()..onTap = _showTermsModal,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class TermsModalContent extends StatefulWidget {
  const TermsModalContent({super.key});

  @override
  State<TermsModalContent> createState() => _TermsModalContentState();
}

class _TermsModalContentState extends State<TermsModalContent>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late final WebViewController _tosController;
  late final WebViewController _ppController;
  bool _tosLoaded = false;
  bool _ppLoaded = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    _tosController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) => setState(() => _tosLoaded = true),
        ),
      )
      ..loadRequest(
        Uri.parse('https://spendsmart-5b05d.web.app/terms-of-service'),
      );

    _ppController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) => setState(() => _ppLoaded = true),
        ),
      )
      ..loadRequest(
        Uri.parse('https://spendsmart-5b05d.web.app/privacy-policy'),
      );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Widget _buildWebView(WebViewController controller, bool loaded) {
    return Stack(
      children: [
        WebViewWidget(
          controller: controller,
          gestureRecognizers: {
            Factory<VerticalDragGestureRecognizer>(
              () => VerticalDragGestureRecognizer(),
            ),
            Factory<HorizontalDragGestureRecognizer>(
              () => HorizontalDragGestureRecognizer(),
            ),
          },
        ),
        if (!loaded) const Center(child: CircularProgressIndicator()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              WidgetText(
                text: "Legal",
                fontSize: 16.sp,
                fontWeight: FontWeight.bold,
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: Colors.grey,
          indicatorColor: AppColors.primary,
          tabs: const [
            Tab(text: "Terms of Service"),
            Tab(text: "Privacy Policy"),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildWebView(_tosController, _tosLoaded),
              _buildWebView(_ppController, _ppLoaded),
            ],
          ),
        ),
        SafeArea(
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
                child: WidgetText(
                  text: "I Understand",
                  textColor: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14.sp,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
