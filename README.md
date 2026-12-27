# Book App

[![Flutter CI](https://github.com/Khaled-shahien/Book_App/actions/workflows/flutter-ci.yml/badge.svg?branch=main)](https://github.com/Khaled-shahien/Book_App/actions/workflows/flutter-ci.yml)

A reading companion built with Flutter. It finds books in the free catalog of
[Open Library](https://openlibrary.org), keeps the shelves you plan, read and
finished, and remembers the page you stopped at. It works without an account and
without a connection; with an account, your books follow you to the next phone.

> Portfolio project. It is not published in an app store.

## Screenshots

From the release build on Android, with real books of the catalog.

| Discover | Book | My books | Find a book |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/01-discover.png" width="200" alt="Discover, with the book being read and rows of books"> | <img src="docs/screenshots/02-book.png" width="200" alt="A book with its shelf, page and note"> | <img src="docs/screenshots/03-my-books.png" width="200" alt="My books, with the goal for the year"> | <img src="docs/screenshots/04-search.png" width="200" alt="Search results with filters"> |

| Subjects | Finished books | Dark | First start |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/05-subjects.png" width="200" alt="Subjects, bound in cloth"> | <img src="docs/screenshots/06-finished.png" width="200" alt="Finished books with ratings"> | <img src="docs/screenshots/07-dark.png" width="200" alt="A book in the dark theme"> | <img src="docs/screenshots/08-welcome.png" width="200" alt="The first page"> |

## Features

- **Discover:** what readers look up today, new books, books that are free to
  read, and two subjects to wander through. The rows are kept on the phone and
  show at once on the next start.
- **Find:** search by title, author or ISBN, or browse 16 subjects. Order the
  results, keep only what is free to read, or choose a language.
- **My books:** shelves for reading, planned and finished books, and a list of
  books to buy.
- **Reading:** the page you are on, a rating, a private note, the day you
  finished, and a goal for the year.
- **Account, if you want one:** your library is copied to it and merged across
  phones. Signing in takes the books you collected as a guest along.
- Light and dark, large text up to 200%, screen readers, phones and tablets.

## Tech stack

- Flutter and Dart (CI pins Flutter 3.47.9), GetX for state and routing
- Open Library over HTTPS with Dio: retries, cancellation, typed failures
- `shared_preferences` for the library on the phone
- Firebase Authentication and Cloud Firestore for accounts, both optional

## Architecture

```text
lib/
├── app.dart            what the whole app shares, themes and routes
├── main.dart           the start with Firebase
├── core/
│   ├── account/        accounts and the session
│   ├── catalog/        the book catalog and its cache
│   ├── library/        the reader's books: model, storage, copy in the account
│   ├── models/         a book
│   ├── navigation/     tabs and routes
│   ├── settings/  theme/  widgets/  error/  utils/
└── features/
    └── account/  book/  browse/  discover/  library/  welcome/
firestore.rules         who may read and write what
firestore-tests/        tests of these rules
tool/demo_main.dart     the app with accounts in memory
```

Every change to a book goes through `LibraryController`. It writes the phone
first and the account second, so nothing waits for the network. Between phones
the newer change of a book wins, and a removed book leaves a mark so that the
others learn about it. The reasons behind the larger choices are in
[docs/DECISIONS.md](docs/DECISIONS.md).

## Getting started

You need Flutter 3.47 or newer. Nothing else: without a Firebase project the app
runs without accounts.

```bash
git clone https://github.com/Khaled-shahien/Book_App.git
cd Book_App
flutter pub get
flutter run
```

To try the accounts without Firebase, start the demo. They live in memory; the
sample account is in the file:

```bash
flutter run -t tool/demo_main.dart
```

To try the real account code without touching a project, start the emulators
of Firebase (they need Java 21) and an Android emulator:

```bash
firebase emulators:start --config firebase.emulator.json --project demo-book
flutter run --dart-define=USE_FIREBASE_EMULATOR=true
```

For real accounts, create the configuration of your own Firebase project with
`flutterfire configure`. The files are ignored by git and must stay out of it.
Then deploy the rules, as described in [docs/RELEASING.md](docs/RELEASING.md).

## Testing

```bash
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze
flutter test
```

They cover the catalog, storage with the format of the first version, merging
between phones, and the flows a reader goes through. Every page is also opened
on a small phone with 200% text, on a tablet and sideways, and checked for
contrast, labels and the size of its buttons in both themes.

The rules of Firestore are tested on a local emulator (Node 20 and Java 21):

```bash
cd firestore-tests
npm ci
npm run test:emulator
```

CI runs all of this for every pull request, and builds the Android App Bundle
and an unsigned iOS release.

## Project status

- Open Library is written by volunteers. Some books have no cover, no
  description or a wrong number of pages; the page number can be corrected.
- It is a shared, free service, and at times slow.
- Passwords are changed through a link by email; there is no other sign-in than
  email and password.

## Credits

Book data and covers: [Open Library](https://openlibrary.org), a project of the
Internet Archive. Fonts: [Inter](assets/fonts/OFL-Inter.txt) and
[Literata](assets/fonts/OFL-Literata.txt), SIL Open Font License.

## License

Released under the [MIT License](LICENSE).

## Maintainer

Built and maintained by [Khaled Shahien](https://github.com/Khaled-shahien).
