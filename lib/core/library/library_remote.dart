import 'package:book_app/core/library/library_entry.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// The books of an account as they are known at one moment.
class RemoteBooks {
  const RemoteBooks(this.entries, {required this.isFromServer});

  final List<LibraryEntry> entries;

  /// False for the copy that Firestore keeps on the phone.
  final bool isFromServer;
}

/// The copy of a library that belongs to the account.
abstract interface class LibraryRemote {
  Stream<RemoteBooks> watch(String userId);

  /// Finishes when the server has the books, so not while offline.
  Future<void> save(String userId, List<LibraryEntry> entries);
}

/// Thrown by a [LibraryRemote] when the account may not store books.
class LibraryRefused implements Exception {
  const LibraryRefused();
}

class FirestoreLibrary implements LibraryRemote {
  FirestoreLibrary({FirebaseFirestore? firestore}) : _given = firestore;

  final FirebaseFirestore? _given;

  /// Most writes that Firestore takes in one batch.
  static const _batchSize = 400;

  CollectionReference<Map<String, dynamic>> _books(String userId) =>
      (_given ?? FirebaseFirestore.instance)
          .collection('users')
          .doc(userId)
          .collection('books');

  /// Ids become document names, which may not hold every character.
  static bool canStore(LibraryEntry entry) =>
      RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(entry.id);

  @override
  Stream<RemoteBooks> watch(String userId) => _books(userId)
      .snapshots(includeMetadataChanges: true)
      .map(
        (snapshot) => RemoteBooks([
          for (final doc in snapshot.docs) ?LibraryEntry.fromJson(doc.data()),
        ], isFromServer: !snapshot.metadata.isFromCache),
      )
      .handleError(_translate);

  @override
  Future<void> save(String userId, List<LibraryEntry> entries) async {
    final books = _books(userId);
    final all = entries.where(canStore).toList();
    for (var start = 0; start < all.length; start += _batchSize) {
      final batch = books.firestore.batch();
      for (final entry in all.skip(start).take(_batchSize)) {
        batch.set(books.doc(entry.id), entry.toJson());
      }
      try {
        await batch.commit();
      } catch (e, st) {
        _translate(e, st);
      }
    }
  }

  static Never _translate(Object error, StackTrace stackTrace) =>
      Error.throwWithStackTrace(
        error is FirebaseException && error.code == 'permission-denied'
            ? const LibraryRefused()
            : error,
        stackTrace,
      );
}
