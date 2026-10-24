import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendsmart/models/trial_warning_config.dart';

final trialWarningConfigProvider = StreamProvider<TrialWarningConfig>((ref) {
  return FirebaseFirestore.instance
      .collection('config')
      .doc('trial_warnings')
      .snapshots()
      .map((snapshot) {
        final data = snapshot.data();
        return data == null
            ? const TrialWarningConfig()
            : TrialWarningConfig.fromMap(data);
      });
});
