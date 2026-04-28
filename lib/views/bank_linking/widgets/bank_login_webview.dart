import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:spendsmart/common/widgets/widget_snackbar.dart';
import 'package:spendsmart/services/bank_linking_service.dart';

class BankLoginWebView extends ConsumerStatefulWidget {
  final String loginUrl;
  final String referenceId;

  const BankLoginWebView({
    super.key,
    required this.loginUrl,
    required this.referenceId,
  });

  @override
  ConsumerState<BankLoginWebView> createState() => _BankLoginWebViewState();
}

class _BankLoginWebViewState extends ConsumerState<BankLoginWebView> {
  late WebViewController _webViewController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _initializeWebView();
  }

  void _initializeWebView() {
    _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            setState(() => _isLoading = true);
            _checkForCallback(url);
          },
          onPageFinished: (String url) {
            setState(() => _isLoading = false);
          },
          onWebResourceError: (WebResourceError error) {
            debugPrint('WebView error: ${error.description}');
            if (mounted) {
              WidgetSnackbar.showError(
                context: context,
                message: "Failed to load bank login page",
              );
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.loginUrl));
  }

  void _checkForCallback(String url) {
    // Check if user has completed bank authentication
    if (url.contains('bank-callback')) {
      _completeAuthentication();
    }
  }

  Future<void> _completeAuthentication() async {
    try {
      final bankLinkingService = ref.read(bankLinkingServiceProvider);
      final success = await bankLinkingService.completeBankLinking(
        widget.referenceId,
      );

      if (mounted) {
        if (success) {
          Navigator.pop(context, true);
        } else {
          WidgetSnackbar.showError(
            context: context,
            message: "Failed to complete bank linking",
          );
        }
      }
    } catch (e) {
      if (mounted) {
        WidgetSnackbar.showError(context: context, message: "Error: $e");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Bank Login"), centerTitle: true),
      body: Stack(
        children: [
          WebViewWidget(controller: _webViewController),
          if (_isLoading)
            Center(child: CircularProgressIndicator(strokeWidth: 2.w)),
        ],
      ),
    );
  }
}
