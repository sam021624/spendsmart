import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:spendsmart/models/onboarding_model.dart';

// Tracks the current page index for the indicator
final onboardingIndexProvider = StateProvider<int>((ref) => 0);

// Fetches the slides from Firebase
final onboardingSlidesProvider = StreamProvider<List<OnboardingModel>>((ref) {
  return FirebaseFirestore.instance
      .collection('cms') // 1. Root Collection
      .doc('main_content') // 2. Document
      .collection(
        'onboarding_slides',
      ) // 5. The collection with your actual slides
      .orderBy('index')
      .snapshots()
      .map((snapshot) {
        print("Fetched ${snapshot.docs.length} slides from Firebase");
        return snapshot.docs
            .map((doc) => OnboardingModel.fromFirestore(doc.data()))
            .toList();
      });
});
