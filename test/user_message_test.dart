import 'package:expense_tracker/core/utils/user_message.dart';
import 'package:expense_tracker/data/repositories/auth_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

String auth(String code, {bool google = false}) => AuthRepository.authError(
  FirebaseAuthException(code: code, message: 'raw firebase text'),
  google: google,
).message;

void main() {
  group('userMessage', () {
    test('shows messages written for users as-is', () {
      expect(
        userMessage(const UserFacingException('Please sign in again.'), 'x'),
        'Please sign in again.',
      );
    });

    test('hides technical errors behind the fallback', () {
      final shown = userMessage(
        Exception('[cloud_firestore/permission-denied] caller lacks access'),
        "Couldn't save the bill. Check your connection and try again.",
      );
      expect(
        shown,
        "Couldn't save the bill. Check your connection and try again.",
      );
      expect(shown, isNot(contains('cloud_firestore')));
    });
  });

  group('sign-in errors', () {
    test('wrong email and wrong password read the same', () {
      for (final code in [
        'user-not-found',
        'wrong-password',
        'invalid-credential',
        'INVALID_LOGIN_CREDENTIALS',
      ]) {
        expect(auth(code), 'Email or password is incorrect.', reason: code);
      }
    });

    test('Google sign-in does not blame an email or password', () {
      expect(
        auth('invalid-credential', google: true),
        "Couldn't sign in with Google. Try again.",
      );
    });

    test('rate limits and network failures say what to do', () {
      expect(auth('too-many-requests'), contains('Wait a few minutes'));
      expect(auth('network-request-failed'), contains('No internet'));
    });

    test('unknown codes never show raw Firebase text', () {
      expect(auth('internal-error'), "Couldn't sign you in. Try again.");
      expect(auth('internal-error'), isNot(contains('raw firebase text')));
    });
  });
}
