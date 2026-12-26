import 'dart:async';

import 'package:book_app/core/account/account_service.dart';
import 'package:book_app/core/library/library_controller.dart';
import 'package:book_app/core/utils/app_logger.dart';
import 'package:get/get.dart';

/// Who is using the app, and whose books are open.
class SessionController extends GetxController {
  SessionController({
    required this.service,
    required this.library,
    this.retryAfter = const Duration(seconds: 30),
  });

  final AccountService service;
  final LibraryController library;
  final Duration retryAfter;

  final _account = Rxn<Account>();
  StreamSubscription<Account?>? _changes;
  Timer? _retry;
  String? _openLibrary;

  Account? get account => _account.value;

  /// False when the app was built without an account server.
  bool get hasAccounts => service is! NoAccountService;

  @override
  void onInit() {
    super.onInit();
    _listen();
  }

  void _listen() {
    _changes = service.changes.listen(
      _changeTo,
      onError: (Object e, StackTrace st) {
        AppLogger.reportError(e, st, reason: 'session');
        // Reading goes on with the books of this phone.
        if (_openLibrary == null) _changeTo(null);
        unawaited(_changes?.cancel());
        _retry = Timer(retryAfter, _listen);
      },
    );
  }

  void _changeTo(Account? account) {
    _account.value = account;
    final owner = account?.id ?? LibraryController.guest;
    if (owner == _openLibrary) return;
    _openLibrary = owner;
    unawaited(library.open(owner));
  }

  /// Deletes the account online, then what this phone keeps for it.
  Future<void> deleteAccount({required String password}) async {
    final id = account?.id;
    if (id == null) return;
    await service.delete(password: password);
    await library.forget(id);
  }

  @override
  void onClose() {
    unawaited(_changes?.cancel());
    _retry?.cancel();
    super.onClose();
  }
}
