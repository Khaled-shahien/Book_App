import 'package:book_app/core/widgets/book_cover_image.dart';
import 'package:book_app/features/details/book_details_page.dart';
import 'package:book_app/features/saved/saved_books.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

class SavedBooksPage extends StatelessWidget {
  const SavedBooksPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        title: const Text('Saved Books'),
      ),
      body: ListenableBuilder(
        listenable: savedBooks,
        builder: (context, _) {
          final books = savedBooks.items.reversed.toList();
          if (books.isEmpty) return const _NoSavedBooks();
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: books.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final book = books[index];
              return Card(
                key: ValueKey(book.id),
                margin: EdgeInsets.zero,
                color: Colors.white,
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),
                  leading: SizedBox(
                    width: 44,
                    height: 64,
                    child: BookCoverImage(
                      url: book.thumbnail,
                      width: 44,
                      placeholder: const Icon(Icons.menu_book),
                    ),
                  ),
                  title: Text(
                    book.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    book.authors,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    tooltip: 'Remove ${book.title} from saved books',
                    icon: const Icon(Icons.favorite, color: Color(0xFF6C63FF)),
                    onPressed: () => savedBooks.remove(book),
                  ),
                  onTap: () => Get.to<void>(() => BookDetailsPage(book: book)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _NoSavedBooks extends StatelessWidget {
  const _NoSavedBooks();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.favorite_border, size: 56, color: Colors.grey[500]),
            const SizedBox(height: 16),
            Text(
              'No saved books yet',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Open a book and tap the heart to keep it here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[700]),
            ),
          ],
        ),
      ),
    );
  }
}
