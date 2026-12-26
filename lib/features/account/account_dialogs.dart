import 'package:book_app/core/account/account_service.dart';
import 'package:book_app/core/account/session_controller.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/core/utils/validators.dart';
import 'package:flutter/material.dart';

/// Closes with true when the name was changed.
class NameDialog extends StatelessWidget {
  const NameDialog({super.key, required this.service, required this.name});

  final AccountService service;
  final String name;

  @override
  Widget build(BuildContext context) => _FormDialog(
    title: 'Your name',
    initialText: name,
    label: 'Name',
    action: 'Save',
    validator: Validators.name,
    onSubmit: (text) => service.changeName(text.trim()),
  );
}

/// Closes with true when the account is gone.
class DeleteAccountDialog extends StatelessWidget {
  const DeleteAccountDialog({super.key, required this.session});

  final SessionController session;

  @override
  Widget build(BuildContext context) => _FormDialog(
    title: 'Delete your account?',
    text:
        'Your account and all books in it are deleted, online and on this '
        'phone. This cannot be undone.',
    label: 'Password',
    action: 'Delete',
    isDanger: true,
    isPassword: true,
    validator: Validators.loginPassword,
    onSubmit: (password) => session.deleteAccount(password: password),
  );
}

/// One field and an action that can fail. It stays open until the action has
/// finished.
class _FormDialog extends StatefulWidget {
  const _FormDialog({
    required this.title,
    required this.label,
    required this.action,
    required this.validator,
    required this.onSubmit,
    this.text,
    this.initialText = '',
    this.isDanger = false,
    this.isPassword = false,
  });

  final String title;
  final String? text;
  final String label;
  final String action;
  final String initialText;
  final bool isDanger;
  final bool isPassword;
  final FormFieldValidator<String> validator;
  final Future<void> Function(String text) onSubmit;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  final _form = GlobalKey<FormState>();
  late final _text = TextEditingController(text: widget.initialText);
  bool _isBusy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isBusy || !_form.currentState!.validate()) return;
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(_text.text);
      if (mounted) Navigator.pop(context, true);
    } on AccountFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_isBusy,
    child: AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.text case final text?) ...[
              Text(text),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _text,
              autofocus: true,
              obscureText: widget.isPassword,
              enabled: !_isBusy,
              textCapitalization: widget.isPassword
                  ? TextCapitalization.none
                  : TextCapitalization.words,
              decoration: InputDecoration(labelText: widget.label),
              validator: widget.validator,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onFieldSubmitted: (_) => _submit(),
            ),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: TextStyle(color: context.colors.danger),
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isBusy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: widget.isDanger
              ? FilledButton.styleFrom(
                  backgroundColor: context.colors.danger,
                  foregroundColor: context.colors.paper,
                )
              : null,
          onPressed: _isBusy ? null : _submit,
          child: Text(_isBusy ? 'One moment' : widget.action),
        ),
      ],
    ),
  );
}
