import 'package:firebase_auth/firebase_auth.dart';

/// Translates raw Firebase / network exceptions into plain, user-friendly
/// messages. Falls back to a generic "try again" string so technical codes
/// never reach the user.
String friendlyErrorMessage(Object error) {
  // ── Firestore errors ───────────────────────────────────────────────────
  if (error is FirebaseException) {
    switch (error.code) {
      case 'unavailable':
      case 'network-request-failed':
        return 'No internet connection. Please check your connection and try again.';
      case 'permission-denied':
        return 'You don\'t have permission to do that. Please sign in again.';
      case 'not-found':
        return 'The data couldn\'t be found. It may have been deleted.';
      case 'already-exists':
        return 'This item already exists.';
      case 'cancelled':
        return 'The action was cancelled. Please try again.';
      case 'deadline-exceeded':
        return 'The request took too long. Please check your connection and try again.';
      case 'resource-exhausted':
        return 'Too many requests. Please wait a moment and try again.';
      case 'unauthenticated':
        return 'Your session has expired. Please sign in again.';
      case 'internal':
        return 'Something went wrong on our end. Please try again later.';
      default:
        return 'Something went wrong. Please try again.';
    }
  }

  // ── Firebase Auth errors ───────────────────────────────────────────────
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'network-request-failed':
        return 'No internet connection. Please check your connection and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'user-not-found':
      case 'wrong-password':
        return 'Incorrect email or password.';
      case 'user-disabled':
        return 'This account has been disabled. Please contact support.';
      case 'requires-recent-login':
        return 'For security, please sign in again before continuing.';
      default:
        return 'Authentication error. Please try again.';
    }
  }

  // ── Argument / validation errors (already friendly) ────────────────────
  if (error is ArgumentError) {
    return error.message?.toString() ?? 'Invalid input. Please check and try again.';
  }

  // ── Generic fallback ───────────────────────────────────────────────────
  final raw = error.toString();

  // Catch leftover Firestore code strings that slipped through as plain text
  if (raw.contains('cloud_firestore/unavailable') ||
      raw.contains('network-request-failed') ||
      raw.contains('Failed host lookup') ||
      raw.contains('SocketException') ||
      raw.contains('Connection refused')) {
    return 'No internet connection. Please check your connection and try again.';
  }

  // Strip noisy prefixes before showing anything else
  return raw
      .replaceFirst('Exception: ', '')
      .replaceFirst('ArgumentError: ', '')
      .replaceFirst('FirebaseException: ', '');
}
