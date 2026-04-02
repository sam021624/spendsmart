import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

final imageServiceProvider = Provider((ref) => ImageService());

class ImageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final ImagePicker _picker = ImagePicker();

  /// Picks an image from camera or gallery
  Future<File?> pickImage(ImageSource source) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        imageQuality: 70, // Reduce quality to 70% for faster upload
        maxWidth: 500, // Resize image to max 500px width
      );
      if (pickedFile != null) {
        return File(pickedFile.path);
      }
      return null;
    } catch (e) {
      debugPrint("Error picking image: $e");
      return null;
    }
  }

  /// Uploads image to Storage, returns the Download URL, and updates Firestore
  Future<String?> uploadAndSyncProfilePicture({
    required String uid,
    required File imageFile,
  }) async {
    try {
      // 1. Define the storage path: users/{uid}/profile_pic.jpg
      final ref = _storage
          .ref()
          .child('users')
          .child(uid)
          .child('profile_pic.jpg');

      // 2. Upload the file
      UploadTask uploadTask = ref.putFile(imageFile);
      TaskSnapshot snapshot = await uploadTask;

      // 3. Get the URL
      final downloadUrl = await snapshot.ref.getDownloadURL();

      // 4. Update Firestore user document
      await _firestore.collection('users').doc(uid).update({
        'profilePicture': downloadUrl,
      });

      return downloadUrl;
    } catch (e) {
      debugPrint("Error uploading image: $e");
      return null;
    }
  }
}
