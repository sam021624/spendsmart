import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// WebView that hosts the Finverse Link UI.
/// When Finverse redirects back to the callback URL, it extracts the
/// authorization `code` query param and pops with it.
/// The parent screen is responsible for calling completeBankLinking(code).
class BankLoginWebView extends StatefulWidget {
  final String loginUrl;
  final String referenceId;

  const BankLoginWebView({
    super.key,
    required this.loginUrl,
    required this.referenceId,
  });

  @override
  State<BankLoginWebView> createState() => _BankLoginWebViewState();
}

class _BankLoginWebViewState extends State<BankLoginWebView> {
  late WebViewController _webViewController;
  bool _isLoading = true;
  bool _initialLoadDone = false;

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
            debugPrint('[BankLoginWebView] Page started: $url');
            if (!_initialLoadDone) {
              setState(() => _isLoading = true);
            }
            _checkForCallback(url);
          },
          onPageFinished: (String url) {
            debugPrint('[BankLoginWebView] Page finished: $url');
            if (mounted) {
              setState(() {
                _isLoading = false;
                _initialLoadDone = true;
              });
            }
          },
          onWebResourceError: (WebResourceError error) {
            // Ignore sub-resource errors (ads, fonts, etc.) — only care about main frame
            if (error.isForMainFrame == true) {
              debugPrint('WebView main frame error: ${error.description}');
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.loginUrl));
  }

  void _checkForCallback(String url) {
    // Finverse redirects to our callback URL with ?code=xxx after auth
    if (!url.contains('bank-callback')) return;

    final uri = Uri.tryParse(url);
    if (uri == null) return;

    final code = uri.queryParameters['code'];
    final error = uri.queryParameters['error'];

    if (error != null) {
      debugPrint('[BankLoginWebView] Finverse error: $error');
      if (mounted) Navigator.pop(context, null);
      return;
    }

    if (code != null && code.isNotEmpty) {
      debugPrint('[BankLoginWebView] Got auth code, popping');
      if (mounted) Navigator.pop(context, code);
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
