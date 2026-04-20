import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:spendsmart/models/user_model.dart';

final authStateProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});

final userDataProvider = StreamProvider<UserModel?>((ref) {
  final user = ref.watch(authStateProvider).value;

  if (user == null) return Stream.value(null);

  return FirebaseFirestore.instance
      .collection('users')
      .doc(user.uid)
      .snapshots()
      .map((snapshot) {
        if (!snapshot.exists || snapshot.data() == null) return null;
        return UserModel.fromMap(snapshot.data()!, snapshot.id);
      });
});

final authServiceProvider = Provider((ref) => AuthService());

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final GoogleSignIn _googleUser = GoogleSignIn.instance;

  Future<User?> signUp({
    required String email,
    required String password,
    required String username,
    required String phoneNumber,
  }) async {
    try {
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      User? user = result.user;

      if (user != null) {
        final trialExpiry = DateTime.now().add(const Duration(days: 30));
        final newUser = UserModel(
          uid: user.uid,
          username: username,
          email: email,
          phoneNumber: phoneNumber,
          monthlyIncome: 0.0,
          trialExpiry: trialExpiry,
        );

        await _firestore.collection('users').doc(user.uid).set(newUser.toMap());
      }
      return user;
    } on FirebaseAuthException catch (e) {
      debugPrint("Error in SignUp: ${e.code}");
      rethrow; // let the caller handle specific codes
    } catch (e) {
      debugPrint("Error in SignUp: $e");
      return null;
    }
  }

  Future<User?> login(String email, String password) async {
    try {
      UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return result.user;
    } on FirebaseAuthException catch (e) {
      debugPrint("Login Error: ${e.message}");
      return null;
    }
  }

  Future<({User? user, bool isNewUser})> signInWithGoogle() async {
    try {
      final String? webClientId = dotenv.env['GOOGLE_WEB_CLIENT_ID'];
      await GoogleSignIn.instance.initialize(serverClientId: webClientId);

      final GoogleSignInAccount googleUser = await GoogleSignIn.instance
          .authenticate();
      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      final userCred = await _auth.signInWithCredential(credential);
      final user = userCred.user;
      bool isNewUser = false;

      if (user != null) {
        final userDoc = await _firestore
            .collection('users')
            .doc(user.uid)
            .get();

        if (!userDoc.exists) {
          isNewUser = true;
          final trialExpiry = DateTime.now().add(const Duration(days: 30));
          // Save minimal data — username/phone collected on next screen
          await _firestore.collection('users').doc(user.uid).set({
            'uid': user.uid,
            'email': user.email ?? '',
            'username': user.displayName ?? '',
            'phoneNumber': '',
            'monthlyIncome': 0.0,
            'totalSavings': 0.0,
            'profilePicture': user.photoURL ?? '',
            'createdAt': FieldValue.serverTimestamp(),
            'trialExpiry': trialExpiry,
          });
        }
      }

      return (user: user, isNewUser: isNewUser);
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message);
    } catch (e) {
      debugPrint("Google Sign-In Error: $e");
      return (user: null, isNewUser: false);
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
    await _googleUser.signOut();
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message);
    }
  }
}
