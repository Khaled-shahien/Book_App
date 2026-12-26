import 'dart:async';

import 'package:book_app/core/account/account_service.dart';
import 'package:book_app/core/account/auth_error_mapper.dart';
import 'package:book_app/core/account/session_controller.dart';
import 'package:book_app/core/library/library_controller.dart';
import 'package:book_app/core/library/library_entry.dart';
import 'package:book_app/core/library/library_store.dart';
import 'package:book_app/core/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../tool/memory_services.dart';
import 'helpers/launch_app.dart';

class _BrokenAccounts extends MemoryAccounts {
  final streams = <StreamController<Account?>>[];

  @override
  Stream<Account?> get changes {
    final stream = StreamController<Account?>();
    streams.add(stream);
    return stream.stream;
  }
}

void main() {
  late LibraryController library;
  late LibraryStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = LibraryStore(await SharedPreferences.getInstance());
    library = LibraryController(store: store, now: () => today);
    addTearDown(library.onClose);
  });

  Future<SessionController> start(AccountService service) async {
    final session = SessionController(
      service: service,
      library: library,
      retryAfter: const Duration(milliseconds: 10),
    )..onInit();
    addTearDown(session.onClose);
    await pumpEventQueue();
    return session;
  }

  test('works without an account server', () async {
    final session = await start(const NoAccountService());

    expect(session.hasAccounts, isFalse);
    library.setStatus(book('Emma'), ReadingStatus.reading);
    await pumpEventQueue();
    expect((await store.read(LibraryController.guest)).entries, hasLength(1));
    expect(
      () => const NoAccountService().signIn(email: 'a@b.co', password: 'x'),
      throwsA(isA<AccountFailure>()),
    );
  });

  test('deleting the account removes its books from the phone', () async {
    final accounts = MemoryAccounts()..add(sara, password: saraPassword);
    final session = await start(accounts);
    await accounts.signIn(email: sara.email, password: saraPassword);
    await pumpEventQueue();
    library.setStatus(book('Emma'), ReadingStatus.reading);
    await pumpEventQueue();

    await expectLater(
      session.deleteAccount(password: 'wrong'),
      throwsA(isA<AccountFailure>()),
    );
    expect((await store.read('sara')).entries, hasLength(1));

    await session.deleteAccount(password: saraPassword);
    await pumpEventQueue();
    expect(session.account, isNull);
    expect((await store.read('sara')).entries, isEmpty);
  });

  test('an error of the account server does not lock the books', () async {
    final accounts = _BrokenAccounts();
    final session = await start(accounts);

    accounts.streams.single.addError(Exception('gone'));
    await pumpEventQueue();
    library.setStatus(book('Emma'), ReadingStatus.reading);
    expect(library.entries, hasLength(1));

    await Future<void>.delayed(const Duration(milliseconds: 40));
    accounts.streams.last.add(sara);
    await pumpEventQueue();
    expect(session.account, sara);
  });

  group('forms', () {
    test('an email needs its parts', () {
      expect(Validators.email(' sara@example.com '), isNull);
      for (final wrong in ['', 'sara', 'sara@', 'sara@example', 'a b@c.de']) {
        expect(Validators.email(wrong), isNotNull, reason: wrong);
      }
    });

    test('a new password needs length, letters and numbers', () {
      expect(Validators.newPassword('secret-1'), isNull);
      for (final wrong in ['', 'short1', 'onlyletters', '1234567890']) {
        expect(Validators.newPassword(wrong), isNotNull, reason: wrong);
      }
      expect(Validators.loginPassword('short'), isNull);
      expect(Validators.confirmPassword('b', 'a'), isNotNull);
    });

    test('a name has 2 to 40 characters', () {
      expect(Validators.name(' منى '), isNull);
      expect(Validators.name('x'), isNotNull);
      expect(Validators.name('x' * 41), isNotNull);
    });

    test('nobody learns from an error whether an address has an account', () {
      expect({
        for (final code in [
          'user-not-found',
          'wrong-password',
          'invalid-credential',
        ])
          AuthErrorMapper.message(code),
      }, hasLength(1));
      expect(AuthErrorMapper.message('nonsense'), isNotEmpty);
    });
  });
}
