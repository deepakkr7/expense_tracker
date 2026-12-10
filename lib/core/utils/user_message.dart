import 'package:flutter/foundation.dart';

/// An error whose message is written for the person using the app and can
/// be shown as-is.
class UserFacingException implements Exception {
  final String message;
  const UserFacingException(this.message);

  @override
  String toString() => message;
}

/// The text to show for [error]: its own message when it was written for
/// users, otherwise [fallback]. Technical details (Firestore codes, stack
/// traces) go to the debug log, never the screen.
String userMessage(Object error, String fallback) {
  if (error is UserFacingException) return error.message;
  debugPrint('$fallback ($error)');
  return fallback;
}
