import 'package:book_app/core/catalog/book_catalog.dart';
import 'package:book_app/core/settings/settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Where the reader types what to look for.
class SearchBox extends StatefulWidget {
  const SearchBox({super.key, required this.onSearch, this.initialText = ''});

  final ValueChanged<String> onSearch;
  final String initialText;

  @override
  State<SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<SearchBox> {
  late final _text = TextEditingController(text: widget.initialText);
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit(String value) {
    final text = value.trim();
    if (BookQuery.words(text).length < BookQuery.minimumLength) {
      setState(
        () => _error = 'Type at least ${BookQuery.minimumLength} letters',
      );
      return;
    }
    Get.find<SettingsController>().rememberSearch(text);
    widget.onSearch(text);
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    textInputAction: TextInputAction.search,
    maxLength: 100,
    onSubmitted: _submit,
    onChanged: (_) => setState(() => _error = null),
    decoration: InputDecoration(
      hintText: 'Title, author or ISBN',
      counterText: '',
      errorText: _error,
      prefixIcon: const Icon(Icons.search_rounded),
      suffixIcon: _text.text.isEmpty
          ? null
          : IconButton(
              tooltip: 'Clear',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => setState(() {
                _text.clear();
                _error = null;
              }),
            ),
    ),
  );
}
