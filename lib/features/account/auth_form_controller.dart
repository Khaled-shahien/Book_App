import 'package:book_app/core/account/account_service.dart';
import 'package:book_app/core/account/auth_error_mapper.dart';
import 'package:book_app/core/utils/app_logger.dart';
import 'package:book_app/core/utils/validators.dart';
import 'package:get/get.dart';

/// Signing in, creating an account and asking for a new password.
class AuthFormController extends GetxController {
  AuthFormController(this._service);

  final AccountService _service;

  final isBusy = false.obs;

  /// Why the last try failed, shown above the button.
  final error = RxnString();

  /// Each of these is true when it worked.
  Future<bool> signIn({required String email, required String password}) =>
      _run(() => _service.signIn(email: email.trim(), password: password));

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) => _run(
    () => _service.register(
      name: name.trim(),
      email: email.trim(),
      password: password,
    ),
  );

  Future<bool> sendPasswordReset(String email) async {
    if (Validators.email(email) != null) {
      error.value = 'Enter your email address first, then ask again.';
      return false;
    }
    return _run(() => _service.sendPasswordReset(email.trim()));
  }

  void clearError() => error.value = null;

  Future<bool> _run(Future<void> Function() action) async {
    // A second tap while the first is on its way changes nothing.
    if (isBusy.value) return false;
    isBusy.value = true;
    error.value = null;
    try {
      await action();
      return true;
    } on AccountFailure catch (e) {
      error.value = e.message;
    } catch (e, st) {
      AppLogger.reportError(e, st, reason: 'account form');
      error.value = AuthErrorMapper.message('unknown');
    } finally {
      isBusy.value = false;
    }
    return false;
  }
}
