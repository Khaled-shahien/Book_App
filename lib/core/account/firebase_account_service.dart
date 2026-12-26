import 'dart:async';

import 'package:book_app/core/account/account_service.dart';
import 'package:book_app/core/account/auth_error_mapper.dart';
import 'package:book_app/core/utils/app_logger.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Accounts in Firebase Authentication, with a profile in `users/{uid}`.
class FirebaseAccountService implements AccountService {
  FirebaseAccountService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  static const _patience = Duration(seconds: 15);

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _profile(String userId) =>
      _firestore.collection('users').doc(userId);

  @override
  bool get isSignedIn => _auth.currentUser != null;

  @override
  Stream<Account?> get changes => Stream.multi((out) {
    var latest = 0;
    final users = _auth.userChanges().listen((user) async {
      final turn = ++latest;
      if (user == null) return out.add(null);
      final account = _accountOf(user, user.displayName);
      out.add(account);
      // Version 1.0.0 changed the name in the profile only, so the profile
      // decides. It arrives later, or never without a connection.
      final name = await _profileName(user.uid);
      if (turn == latest && name != null && name != account.name) {
        out.add(_accountOf(user, name));
      }
    }, onError: out.addError);
    out.onCancel = users.cancel;
  });

  Future<String?> _profileName(String userId) async {
    try {
      final profile = await _profile(userId).get().timeout(_patience);
      final name = profile.data()?['name'];
      return name is String && name.trim().isNotEmpty ? name.trim() : null;
    } catch (e, st) {
      AppLogger.reportError(e, st, reason: 'profile not loaded');
      return null;
    }
  }

  Account _accountOf(User user, String? name) =>
      Account(id: user.uid, email: user.email ?? '', name: name?.trim() ?? '');

  @override
  Future<void> signIn({required String email, required String password}) =>
      _run(
        () => _auth.signInWithEmailAndPassword(
          email: email,
          // Spaces around a password belong to it.
          password: password,
        ),
      );

  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) => _run(() async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user;
    if (user == null) throw const AccountFailure('Something went wrong.');
    // The account exists from here on. A profile that cannot be written must
    // not send the reader back to a form that would say "already exists".
    try {
      await user.updateDisplayName(name);
      await _profile(user.uid).set(_newProfile(user, name)).timeout(_patience);
    } catch (e, st) {
      AppLogger.reportError(e, st, reason: 'profile not created');
    }
  });

  /// The fields and values that `firestore.rules` ask of a new profile.
  Map<String, Object> _newProfile(User user, String name) => {
    'name': name,
    'email': user.email ?? '',
    'phone': '',
    'ordersCount': 0,
    'favoritesCount': 0,
    'reviewsCount': 0,
    'createdAt': FieldValue.serverTimestamp(),
  };

  @override
  Future<void> sendPasswordReset(String email) => _run(() async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      // Answering this would tell who has an account.
      if (e.code != 'user-not-found') rethrow;
    }
  });

  @override
  Future<void> changeName(String name) => _run(() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final profile = _profile(user.uid);
    await _onServer((transaction) async {
      final stored = await transaction.get(profile);
      stored.exists
          ? transaction.update(profile, {'name': name})
          : transaction.set(profile, _newProfile(user, name));
    });
    await user.updateDisplayName(name);
  });

  /// A transaction needs the server. A plain write would wait in a queue
  /// while offline, and happen after the reader was told that it failed.
  Future<void> _onServer(TransactionHandler<void> change) =>
      _firestore.runTransaction(change, timeout: _patience).timeout(_patience);

  @override
  Future<void> signOut() => _run(_auth.signOut);

  @override
  Future<void> delete({required String password}) => _run(() async {
    final user = _auth.currentUser;
    if (user == null) return;
    // First, because Firebase refuses to delete an account whose session is
    // old, and by then the books would already be gone.
    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(
          email: user.email ?? '',
          password: password,
        ),
      );
    } on FirebaseAuthException catch (e) {
      final text = AuthErrorMapper.message(e.code);
      throw AccountFailure(
        text == AuthErrorMapper.invalidCredentials
            ? AuthErrorMapper.wrongPassword
            : text,
      );
    }
    await _deleteBooks(user.uid);
    await _onServer(
      (transaction) async => transaction.delete(_profile(user.uid)),
    );
    await user.delete();
  });

  Future<void> _deleteBooks(String userId) async {
    final books = _profile(userId).collection('books');
    try {
      while (true) {
        final some = await books
            .limit(200)
            .get(const GetOptions(source: Source.server))
            .timeout(_patience);
        if (some.docs.isEmpty) return;
        final batch = _firestore.batch();
        for (final doc in some.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit().timeout(_patience);
      }
    } on FirebaseException catch (e) {
      // Without permission to read them there was none to write them either.
      if (e.code != 'permission-denied') rethrow;
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on AccountFailure {
      rethrow;
    } on FirebaseException catch (e, st) {
      AppLogger.reportError(e, st, reason: 'account action failed');
      throw AccountFailure(AuthErrorMapper.message(e.code));
    } on TimeoutException {
      throw AccountFailure(AuthErrorMapper.message('deadline-exceeded'));
    } catch (e, st) {
      AppLogger.reportError(e, st, reason: 'account action failed');
      throw AccountFailure(AuthErrorMapper.message('unknown'));
    }
  }
}
