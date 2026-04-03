import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:spendsmart/models/onboarding_model.dart';

final onboardingIndexProvider = StateProvider<int>((ref) => 0);

final onboardingSlidesProvider = StreamProvider<List<OnboardingModel>>((ref) {
  return FirebaseFirestore.instance
      .collection('cms')
      .doc('main_content')
      .collection('onboarding_slides')
      .orderBy('index')
      .snapshots()
      .map((snapshot) {
        print("Fetched ${snapshot.docs.length} slides from Firebase");
        return snapshot.docs
            .map((doc) => OnboardingModel.fromFirestore(doc.data()))
            .toList();
      });
});

final authContentProvider = FutureProvider.family<OnboardingModel?, String>((
  ref,
  pageKey,
) async {
  final doc = await FirebaseFirestore.instance
      .collection('cms')
      .doc('main_content')
      .collection('auth_pages')
      .doc(pageKey)
      .get();

  if (doc.exists) {
    return OnboardingModel.fromFirestore(doc.data()!);
  }
  return null;
});

final envelopeTemplatesProvider = FutureProvider<List<dynamic>>((ref) async {
  final snap = await FirebaseFirestore.instance
      .collection('cms')
      .doc('main_content')
      .collection('envelope_templates')
      .orderBy('order')
      .get();
  return snap.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
});
