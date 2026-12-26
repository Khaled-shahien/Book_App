import 'package:book_app/core/library/library_controller.dart';
import 'package:book_app/core/library/library_entry.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/core/widgets/messages.dart';
import 'package:book_app/core/widgets/sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// Asks how far the reader is.
Future<void> showPageSheet(BuildContext context, LibraryEntry entry) =>
    showAppSheet(context, _PageSheet(entry: entry));

class _PageSheet extends StatefulWidget {
  const _PageSheet({required this.entry});

  final LibraryEntry entry;

  @override
  State<_PageSheet> createState() => _PageSheetState();
}

class _PageSheetState extends State<_PageSheet> {
  final _form = GlobalKey<FormState>();
  late final _page = _selected(
    widget.entry.page == 0 ? '' : '${widget.entry.page}',
  );
  late final _pages = TextEditingController(
    text: widget.entry.book.pageCount == 0
        ? ''
        : '${widget.entry.book.pageCount}',
  );

  /// All of [text] selected, so that typing the new page replaces it.
  static TextEditingController _selected(String text) =>
      TextEditingController.fromValue(
        TextEditingValue(
          text: text,
          selection: TextSelection(baseOffset: 0, extentOffset: text.length),
        ),
      );

  @override
  void dispose() {
    _page.dispose();
    _pages.dispose();
    super.dispose();
  }

  String? _checkPage(String? value) {
    final page = int.tryParse(value ?? '');
    if (page == null) return 'Enter the page number';
    final pages = int.tryParse(_pages.text) ?? 0;
    return pages > 0 && page > pages ? 'The book ends at $pages' : null;
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final page = int.parse(_page.text);
    final pages = int.tryParse(_pages.text) ?? 0;
    final library = Get.find<LibraryController>()
      ..setPage(widget.entry.id, page, pages: pages);
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    if (pages > 0 && page == pages) {
      messenger.say(
        'That was the last page.',
        action: 'Mark as finished',
        onAction: () {
          if (library.entryOf(widget.entry.id) case final entry?) {
            library.setStatus(entry.book, ReadingStatus.finished);
          }
        },
      );
    }
  }

  void _finish() {
    final messenger = ScaffoldMessenger.of(context);
    final library = Get.find<LibraryController>();
    final undo = library.undoTo(widget.entry);
    library.setStatus(widget.entry.book, ReadingStatus.finished);
    Navigator.pop(context);
    messenger.say(
      '"${widget.entry.book.title}" is finished.',
      action: 'Undo',
      onAction: undo,
    );
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Where are you?', style: context.texts.titleLarge),
        const SizedBox(height: 4),
        Text(widget.entry.book.title, style: context.texts.bodyMedium),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Expanded(
              child: _NumberField(
                controller: _page,
                label: 'Page',
                autofocus: true,
                validator: _checkPage,
                onSubmitted: _save,
              ),
            ),
            Expanded(
              child: _NumberField(
                controller: _pages,
                label: 'Of',
                onSubmitted: _save,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        FilledButton(onPressed: _save, child: const Text('Save')),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: _finish, child: const Text('I finished it')),
      ],
    ),
  );
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.onSubmitted,
    this.validator,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;
  final VoidCallback onSubmitted;
  final FormFieldValidator<String>? validator;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    autofocus: autofocus,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(5),
    ],
    autovalidateMode: AutovalidateMode.onUserInteractionIfError,
    validator: validator,
    onFieldSubmitted: (_) => onSubmitted(),
    decoration: InputDecoration(labelText: label),
  );
}
