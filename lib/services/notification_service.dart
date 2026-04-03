import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

class NotificationService {
  static final _messaging = FirebaseMessaging.instance;

  static Future<void> init() async {
    await _messaging.requestPermission(alert: true, badge: true, sound: true);

    // On iOS, wait for APNs token before getting FCM token
    if (Platform.isIOS) {
      final apns = await _messaging.getAPNSToken().catchError((_) => null);
      if (apns == null) {
        // APNs not ready (simulator or first launch) — skip token save for now
        debugPrint('APNs token not available, skipping FCM token registration');
        _messaging.onTokenRefresh.listen(_saveToken);
        return;
      }
    }

    final token = await _messaging.getToken().catchError((_) => null);
    if (token != null) await _saveToken(token);

    _messaging.onTokenRefresh.listen(_saveToken);

    FirebaseMessaging.onMessage.listen((message) {
      debugPrint('FCM foreground: ${message.notification?.title}');
    });
  }

  static Future<void> _saveToken(String token) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await FirebaseFirestore.instance.collection('users').doc(uid).update({
      'fcmToken': token,
    });
  }
}
