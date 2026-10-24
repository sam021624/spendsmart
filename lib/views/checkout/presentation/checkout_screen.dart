import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/views/home/navigation_screen.dart';
import 'package:webview_flutter/webview_flutter.dart';

class CheckoutScreen extends StatefulWidget {
  final String checkoutUrl;
  final String transactionId;

  const CheckoutScreen({
    super.key,
    required this.checkoutUrl,
    required this.transactionId,
  });

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  late final WebViewController _controller;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  _paymentStatusSubscription;
  var _hasRedirected = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..loadRequest(Uri.parse(widget.checkoutUrl));
    _observePaymentStatus();
  }

  void _observePaymentStatus() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _paymentStatusSubscription = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('paymentTransactions')
        .doc(widget.transactionId)
        .snapshots()
        .listen((snapshot) {
          final status = snapshot.data()?['status'];
          if (!mounted || _hasRedirected || status != 'paid') return;

          _hasRedirected = true;
          _paymentStatusSubscription?.cancel();
          context.pushAndClear(
            const NavigationScreen(showPremiumSuccess: true),
          );
        });
  }

  @override
  void dispose() {
    _paymentStatusSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const WidgetText(text: 'Checkout')),
      body: WebViewWidget(controller: _controller),
    );
  }
}
