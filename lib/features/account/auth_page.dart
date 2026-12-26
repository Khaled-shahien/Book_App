import 'package:book_app/core/account/session_controller.dart';
import 'package:book_app/core/navigation/app_pages.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/core/utils/validators.dart';
import 'package:book_app/core/widgets/messages.dart';
import 'package:book_app/features/account/auth_form_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Signing in and, with [isNew], creating an account.
class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.isNew});

  final bool isNew;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _again = TextEditingController();
  final _againFocus = FocusNode();
  late final _tag = '${identityHashCode(this)}';
  late final _auth = Get.put(
    AuthFormController(Get.find<SessionController>().service),
    tag: _tag,
  );

  bool _isPasswordShown = false;

  @override
  void dispose() {
    for (final text in [_name, _email, _password, _again]) {
      text.dispose();
    }
    _againFocus.dispose();
    Get.delete<AuthFormController>(tag: _tag);
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final messenger = ScaffoldMessenger.of(context);
    final isDone = widget.isNew
        ? await _auth.register(
            name: _name.text,
            email: _email.text,
            password: _password.text,
          )
        : await _auth.signIn(email: _email.text, password: _password.text);
    if (!isDone) return;
    goHome();
    messenger.say(
      widget.isNew ? 'Your account is ready.' : 'You are signed in.',
    );
  }

  Future<void> _forgot() async {
    final messenger = ScaffoldMessenger.of(context);
    if (await _auth.sendPasswordReset(_email.text)) {
      // The same answer for every address, so that nobody can find out who
      // has an account.
      messenger.say('If this address has an account, a link is on its way.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.isNew;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Form(
              key: _form,
              onChanged: _auth.clearError,
              autovalidateMode: AutovalidateMode.onUserInteractionIfError,
              child: AutofillGroup(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        isNew ? 'Create an account' : 'Sign in',
                        style: context.texts.headlineMedium,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your books stay with your account, on every phone you '
                      'use.',
                      style: context.texts.bodyMedium,
                    ),
                    const SizedBox(height: 24),
                    if (isNew) ...[
                      TextFormField(
                        controller: _name,
                        decoration: const InputDecoration(labelText: 'Name'),
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.name],
                        validator: Validators.name,
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      controller: _email,
                      decoration: const InputDecoration(labelText: 'Email'),
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      autofillHints: const [AutofillHints.email],
                      validator: Validators.email,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _password,
                      obscureText: !_isPasswordShown,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        helperText: isNew
                            ? 'At least 8 characters, letters and numbers'
                            : null,
                        helperMaxLines: 2,
                        suffixIcon: IconButton(
                          tooltip: _isPasswordShown
                              ? 'Hide password'
                              : 'Show password',
                          icon: Icon(
                            _isPasswordShown
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                          onPressed: () => setState(
                            () => _isPasswordShown = !_isPasswordShown,
                          ),
                        ),
                      ),
                      textInputAction: isNew
                          ? TextInputAction.next
                          : TextInputAction.done,
                      autofillHints: [
                        if (isNew)
                          AutofillHints.newPassword
                        else
                          AutofillHints.password,
                      ],
                      validator: isNew
                          ? Validators.newPassword
                          : Validators.loginPassword,
                      // The next thing on the page is the button that shows
                      // the password.
                      onFieldSubmitted: (_) =>
                          isNew ? _againFocus.requestFocus() : _submit(),
                    ),
                    if (isNew) ...[
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _again,
                        focusNode: _againFocus,
                        obscureText: !_isPasswordShown,
                        decoration: const InputDecoration(
                          labelText: 'Password again',
                        ),
                        textInputAction: TextInputAction.done,
                        validator: (value) =>
                            Validators.confirmPassword(value, _password.text),
                        onFieldSubmitted: (_) => _submit(),
                      ),
                    ],
                    if (!isNew)
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton(
                          onPressed: _forgot,
                          child: const Text('Forgot your password?'),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Obx(
                      () => _auth.error.value == null
                          ? const SizedBox.shrink()
                          : Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  _auth.error.value!,
                                  style: context.texts.bodyLarge!.copyWith(
                                    color: context.colors.danger,
                                  ),
                                ),
                              ),
                            ),
                    ),
                    Obx(
                      () => FilledButton(
                        onPressed: _auth.isBusy.value ? null : _submit,
                        child: Text(
                          _auth.isBusy.value
                              ? 'One moment'
                              : isNew
                              ? 'Create account'
                              : 'Sign in',
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => Get.offNamed<void>(
                        isNew ? Routes.signIn : Routes.register,
                      ),
                      child: Text(
                        isNew
                            ? 'I already have an account'
                            : 'Create an account',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
