import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:webview_flutter/webview_flutter.dart';

class TermsAndAgreement extends StatefulWidget {
  const TermsAndAgreement({super.key});

  @override
  State<TermsAndAgreement> createState() => _TermsAndAgreementState();
}

class _TermsAndAgreementState extends State<TermsAndAgreement> {
  bool isChecked = false;

  void _openUrl(String url, String title) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _WebViewScreen(url: url, title: title),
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
                  recognizer: TapGestureRecognizer()
                    ..onTap = () => _openUrl(
                      'https://spendsmart-5b05d.web.app/terms-of-service',
                      'Terms of Service',
                    ),
                ),
                const TextSpan(text: ' and '),
                TextSpan(
                  text: 'Privacy Policy.',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Poppins',
                  ),
                  recognizer: TapGestureRecognizer()
                    ..onTap = () => _openUrl(
                      'https://spendsmart-5b05d.web.app/privacy-policy',
                      'Privacy Policy',
                    ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _WebViewScreen extends StatefulWidget {
  final String url;
  final String title;

  const _WebViewScreen({required this.url, required this.title});

  @override
  State<_WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<_WebViewScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) => setState(() => _isLoading = false),
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        title: Text(widget.title),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
