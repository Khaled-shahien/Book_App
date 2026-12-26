import 'package:flutter/material.dart';

/// Shows [text] at the bottom, in place of the message before it. The
/// messenger is given by the caller, because the page may be gone by now.
extension Messages on ScaffoldMessengerState {
  void say(String text, {String? action, VoidCallback? onAction}) {
    hideCurrentSnackBar();
    showSnackBar(
      SnackBar(
        content: Text(text),
        // Time to reach the button for someone who uses a screen reader.
        persist: action != null && MediaQuery.accessibleNavigationOf(context),
        action: action == null
            ? null
            : SnackBarAction(label: action, onPressed: onAction!),
      ),
    );
  }
}
