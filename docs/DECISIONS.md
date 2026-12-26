# Decisions

Why the app is the way it is. Newer decisions replace older ones; the history of
this file has those.

| Decision | Reason |
|---|---|
| Books come from Open Library instead of Google Books | Google Books answers requests without a key with "quota exceeded", so the shop windows were empty. Open Library needs no key, allows this use, and knows which books can be read for free. |
| A library with reading progress instead of a cart | The cart had a made-up price and no checkout. What was in it is now the list "To buy". |
| No account is needed | Search, shelves, progress and notes work without one. An account adds the copy online. |
| The phone has the library, the account has a copy | The app works the same offline. The newer change of a book wins; a removed book stays as a mark, so that other phones learn about it. |
| Books collected without the account are joined with its copy, not compared by time | A tap on "Want to read" on a new phone would otherwise be the newest change, and replace a finished book with its rating and note. |
| The goal for the year stays on the phone | It is one number that takes a second to set again, and needs no document and rules of its own. |
| One document per book in Firestore | A change writes one small document, and two phones that change different books never disturb each other. |
| GetX for state and routing | The app was built with it, and nothing here needs more. |
| Fonts are part of the app | They were downloaded at the first start, which failed offline and told Google about every reader. |
| New passwords need 8 characters with letters and numbers; signing in checks nothing | Accounts made under older rules must keep working. |
| Signing in never tells whether an address has an account | Otherwise anyone could find out who uses the app. |
| Deleting an account asks for the password | Firebase refuses to delete an account whose session is old, and by then the books would already be gone. |
