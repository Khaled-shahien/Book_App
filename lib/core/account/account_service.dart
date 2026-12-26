/// The person who is signed in.
class Account {
  const Account({required this.id, required this.email, this.name = ''});

  final String id;
  final String email;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is Account &&
      other.id == id &&
      other.email == email &&
      other.name == name;

  @override
  int get hashCode => Object.hash(id, email, name);
}

/// An account action that failed, with a text for the reader.
class AccountFailure implements Exception {
  const AccountFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Accounts of the app. Every action throws [AccountFailure] on error.
abstract interface class AccountService {
  /// Whether someone is signed in, known at once when the app starts.
  bool get isSignedIn;

  /// The account now, then every change. Null means signed out.
  Stream<Account?> get changes;

  Future<void> signIn({required String email, required String password});

  Future<void> register({
    required String name,
    required String email,
    required String password,
  });

  Future<void> sendPasswordReset(String email);

  Future<void> changeName(String name);

  Future<void> signOut();

  /// Deletes the account and everything stored online for it.
  Future<void> delete({required String password});
}

/// Used when the app was built without a Firebase project.
class NoAccountService implements AccountService {
  const NoAccountService();

  static const message = 'This build has no account server.';

  @override
  bool get isSignedIn => false;

  @override
  Stream<Account?> get changes => Stream.value(null);

  Future<Never> _fail() async => throw const AccountFailure(message);

  @override
  Future<void> signIn({required String email, required String password}) =>
      _fail();

  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) => _fail();

  @override
  Future<void> sendPasswordReset(String email) => _fail();

  @override
  Future<void> changeName(String name) => _fail();

  @override
  Future<void> signOut() => _fail();

  @override
  Future<void> delete({required String password}) => _fail();
}
