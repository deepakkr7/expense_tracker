import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import '../../core/services/notification_service.dart';
import '../../core/utils/money.dart';
import 'income_ledger.dart';
import '../../core/utils/user_message.dart';

class AuthRepository {
  FirebaseAuth get _auth => FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _firestore;

  AuthRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  // Get current user
  User? get currentUser => _auth.currentUser;

  // Auth state changes stream
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      if (e.code != 'user-not-found') rethrow;
    }
  }

  // Register with email and password
  Future<UserModel?> registerWithEmail({
    required String email,
    required String password,
    required String name,
  }) async {
    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (userCredential.user != null) {
        // Create user document in Firestore
        final userModel = UserModel(
          id: userCredential.user!.uid,
          email: email,
          name: name,
          createdAt: DateTime.now(),
        );

        await _firestore
            .collection('expense_tracker')
            .doc('users')
            .collection('users')
            .doc(userCredential.user!.uid)
            .set(userModel.toMap());

        return userModel;
      }
      return null;
    } on FirebaseAuthException catch (e) {
      throw authError(e);
    }
  }

  // Login with email and password
  Future<UserModel?> loginWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (userCredential.user != null) {
        return await getUserData(userCredential.user!.uid);
      }
      return null;
    } on FirebaseAuthException catch (e) {
      throw authError(e);
    }
  }

  // Google Sign-In
  Future<UserModel?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        return null; // User canceled sign-in
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);

      if (userCredential.user != null) {
        final user = userCredential.user!;

        // Check if user document exists
        final doc = await _firestore
            .collection('expense_tracker')
            .doc('users')
            .collection('users')
            .doc(user.uid)
            .get();

        UserModel userModel;
        if (!doc.exists) {
          // Create new user document
          userModel = UserModel(
            id: user.uid,
            email: user.email ?? '',
            name: user.displayName ?? 'User',
            photoUrl: user.photoURL,
            createdAt: DateTime.now(),
          );
          await _firestore
              .collection('expense_tracker')
              .doc('users')
              .collection('users')
              .doc(user.uid)
              .set(userModel.toMap());
        } else {
          userModel = (await getUserData(user.uid))!;
        }

        return userModel;
      }
      return null;
    } on FirebaseAuthException catch (e) {
      throw authError(e, google: true);
    }
  }

  // Logout
  Future<void> logout() async {
    await _auth.signOut();
    try {
      await NotificationService().cancelAll();
    } catch (_) {
      // Signing out must still succeed if the notification plugin is unavailable.
    }
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
  }

  // Get user data from Firestore
  Future<UserModel?> getUserData(String userId) async {
    try {
      final doc = await _firestore
          .collection('expense_tracker')
          .doc('users')
          .collection('users')
          .doc(userId)
          .get();
      if (doc.exists) {
        final data = doc.data()!;
        if (data['incomeMonths'] == null) {
          // Preview the opening/recorded split without changing remote data.
          // The first financial transaction persists the versioned ledger.
          final ledger = await IncomeLedger.read(doc.reference, data);
          return UserModel.fromMap({...data, ...ledger.toProfile()});
        }
        return UserModel.fromMap(data);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get user data: $e');
    }
  }

  // Read and update the current account's email-discovery preference.
  Future<bool> getDiscoverable(String userId) async {
    final profile = await _firestore
        .doc('expense_tracker/users/users/$userId')
        .get();
    return profile.data()?['discoverable'] == true;
  }

  Future<void> setDiscoverable(String userId, bool enabled) {
    // Patch only this preference; do not overwrite financial/profile fields.
    return _firestore.doc('expense_tracker/users/users/$userId').update({
      'discoverable': enabled,
    });
  }

  // Update user data
  Future<UserModel> updateUserData(
    UserModel user, {
    bool updateIncome = false,
  }) async {
    try {
      final ref = _firestore
          .collection('expense_tracker')
          .doc('users')
          .collection('users')
          .doc(user.id);
      return await _firestore.runTransaction((tx) async {
        final snapshot = await tx.get(ref);
        final previous = snapshot.data()!;
        final patch = user.toMap()
          ..remove('monthlyIncome')
          ..remove('lastIncomeSetMonth');
        if (updateIncome) {
          final ledger = await IncomeLedger.read(ref, previous);
          final period = user.lastIncomeSetMonth ?? DateTime.now();
          ledger.entry(period)['openingMinor'] = Money.minor(
            user.monthlyIncome,
          );
          patch.addAll(ledger.toProfile());
          patch['lastIncomeSetMonth'] = period.toIso8601String();
          patch['lastEnteredIncome'] = user.monthlyIncome;
        }
        tx.update(ref, patch);
        final updated = {...previous, ...patch};
        if (updated['incomeMonths'] == null) {
          final ledger = await IncomeLedger.read(ref, updated);
          return UserModel.fromMap({...updated, ...ledger.toProfile()});
        }
        return UserModel.fromMap(updated);
      });
    } catch (e) {
      throw Exception('Failed to update user data: $e');
    }
  }

  // Maps Firebase Auth errors to messages for the person signing in. Wrong
  // email and wrong password share one message so the form does not reveal
  // which emails have accounts.
  @visibleForTesting
  static UserFacingException authError(
    FirebaseAuthException e, {
    bool google = false,
  }) {
    final message = switch (e.code) {
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' ||
      'INVALID_LOGIN_CREDENTIALS' when !google =>
        'Email or password is incorrect.',
      'email-already-in-use' =>
        'An account already exists with this email. Sign in instead.',
      'weak-password' => 'Use at least 6 characters for your password.',
      'invalid-email' => 'Enter a valid email address, like name@example.com.',
      'user-disabled' =>
        'This account has been disabled. Contact bytesforges@gmail.com for help.',
      'too-many-requests' =>
        'Too many attempts. Wait a few minutes and try again.',
      'network-request-failed' =>
        'No internet connection. Check your connection and try again.',
      'account-exists-with-different-credential' =>
        'This email already has an account with a different sign-in method. '
            'Sign in with your email and password.',
      _ => null,
    };
    if (message == null) {
      debugPrint('Auth failed: ${e.code} ${e.message}');
      return UserFacingException(
        google
            ? "Couldn't sign in with Google. Try again."
            : "Couldn't sign you in. Try again.",
      );
    }
    return UserFacingException(message);
  }
}
