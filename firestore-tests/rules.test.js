import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  serverTimestamp,
  setDoc,
  setLogLevel,
  updateDoc,
  writeBatch,
} from 'firebase/firestore';

const ALICE = 'alice';
const BOB = 'bob';
const BOOK = 'OL893415W';

let env;

const as = (uid) =>
  env.authenticatedContext(uid, { email: `${uid}@example.com` }).firestore();
const guest = () => env.unauthenticatedContext().firestore();
const profileRef = (db, uid = ALICE) => doc(db, `users/${uid}`);
const bookRef = (db, id = BOOK, uid = ALICE) => doc(db, `users/${uid}/books/${id}`);

const profile = (changes = {}) => ({
  name: 'Alice',
  email: 'alice@example.com',
  phone: '',
  ordersCount: 0,
  favoritesCount: 0,
  reviewsCount: 0,
  createdAt: serverTimestamp(),
  ...changes,
});

/** A book with everything, as LibraryEntry.toJson() in the app writes it. */
const entry = (changes = {}, book = {}) => ({
  book: {
    id: BOOK,
    title: 'Dune',
    authors: ['Frank Herbert'],
    coverUrl: 'https://covers.openlibrary.org/b/id/11481354-L.jpg',
    description: 'Sand.',
    year: 1965,
    subjects: ['Fiction'],
    rating: 4.3,
    ratingsCount: 477,
    pageCount: 604,
    access: 'borrow',
    source: 'openLibrary',
    ...book,
  },
  status: 'finished',
  toBuy: false,
  page: 604,
  myRating: 5,
  note: 'رواية طويلة',
  addedAt: 1798243200000,
  updatedAt: 1798243200001,
  startedAt: 1798243200000,
  finishedAt: 1798243200001,
  removed: false,
  ...changes,
});

const without = (object, ...keys) =>
  Object.fromEntries(Object.entries(object).filter(([key]) => !keys.includes(key)));

/** Writes data without the rules, as the console would. */
async function seed(path, data) {
  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), path), data);
  });
}

before(async () => {
  setLogLevel('error');
  env = await initializeTestEnvironment({
    projectId: 'demo-book',
    firestore: {
      rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

beforeEach(() => env.clearFirestore());
after(() => env.cleanup());

describe('a profile', () => {
  it('belongs to its account alone', async () => {
    await seed(`users/${ALICE}`, profile());
    await assertSucceeds(getDoc(profileRef(as(ALICE))));
    await assertFails(getDoc(profileRef(as(BOB))));
    await assertFails(getDoc(profileRef(guest())));
    await assertFails(getDocs(collection(as(ALICE), 'users')));
    await assertFails(deleteDoc(profileRef(as(BOB))));
    await assertSucceeds(deleteDoc(profileRef(as(ALICE))));
  });

  it('starts with the own address and without counters', async () => {
    await assertFails(setDoc(profileRef(as(BOB)), profile()));
    await assertFails(setDoc(profileRef(as(ALICE)), profile({ email: 'x@y.zz' })));
    await assertFails(setDoc(profileRef(as(ALICE)), profile({ reviewsCount: 5 })));
    await assertFails(setDoc(profileRef(as(ALICE)), profile({ isAdmin: true })));
    await assertSucceeds(setDoc(profileRef(as(ALICE)), profile()));
  });

  it('can change its name, not its counters', async () => {
    await seed(`users/${ALICE}`, profile());
    await assertSucceeds(updateDoc(profileRef(as(ALICE)), { name: 'منى' }));
    await assertFails(updateDoc(profileRef(as(ALICE)), { name: '' }));
    await assertFails(updateDoc(profileRef(as(ALICE)), { name: 'x'.repeat(41) }));
    await assertFails(updateDoc(profileRef(as(ALICE)), { ordersCount: 9 }));
    await assertFails(updateDoc(profileRef(as(BOB)), { name: 'Bob' }));
  });
});

describe('a library', () => {
  it('belongs to its account alone', async () => {
    await seed(`users/${ALICE}/books/${BOOK}`, entry());
    await assertSucceeds(getDocs(collection(as(ALICE), `users/${ALICE}/books`)));
    await assertFails(getDocs(collection(as(BOB), `users/${ALICE}/books`)));
    await assertFails(getDocs(collection(guest(), `users/${ALICE}/books`)));
    await assertFails(setDoc(bookRef(as(BOB)), entry()));
    await assertFails(setDoc(bookRef(guest()), entry()));
    await assertFails(deleteDoc(bookRef(as(BOB))));
    await assertSucceeds(deleteDoc(bookRef(as(ALICE))));
  });

  it('takes every kind of book the app writes', async () => {
    const db = as(ALICE);
    await assertSucceeds(setDoc(bookRef(db), entry()));
    // Only on the list to buy, never opened.
    await assertSucceeds(
      setDoc(bookRef(db), without(entry({ toBuy: true }), 'status', 'startedAt', 'finishedAt')),
    );
    // Kept by version 1.0.0 from Google Books, with little known about it.
    await assertSucceeds(
      setDoc(bookRef(db, 'zyTCAlFPjgYC'), {
        ...entry(),
        book: {
          id: 'zyTCAlFPjgYC',
          title: 'Untitled',
          authors: [],
          coverUrl: '',
          description: '',
          subjects: [],
          rating: 0,
          ratingsCount: 0,
          pageCount: 0,
          access: 'unknown',
          source: 'googleBooks',
        },
      }),
    );
    await assertSucceeds(setDoc(bookRef(db), entry({ removed: true })));
  });

  it('takes a full batch of books at once', async () => {
    const db = as(ALICE);
    const batch = writeBatch(db);
    for (let i = 0; i < 400; i += 1) {
      batch.set(bookRef(db, `OL${i}W`), entry({}, { id: `OL${i}W` }));
    }
    await assertSucceeds(batch.commit());
  });

  it('takes the longest texts and refuses longer ones', async () => {
    const mine = bookRef(as(ALICE));
    await assertSucceeds(
      setDoc(mine, entry({ note: '😀'.repeat(2000) }, { description: 'x'.repeat(4000) })),
    );
    await assertFails(setDoc(mine, entry({ note: 'x'.repeat(16001) })));
    await assertFails(setDoc(mine, entry({}, { description: 'x'.repeat(4001) })));
    await assertFails(setDoc(mine, entry({}, { title: 'x'.repeat(2001) })));
  });

  it('refuses what is not a book', async () => {
    const mine = bookRef(as(ALICE));
    for (const wrong of [
      { hello: 'world' },
      without(entry(), 'book'),
      without(entry(), 'updatedAt'),
      entry({ extra: 1 }),
      entry({ status: 'lost' }),
      entry({ myRating: 6 }),
      entry({ page: -1 }),
      entry({ updatedAt: '2026' }),
      entry({ updatedAt: 9999999999999 }),
      entry({ removed: 'no' }),
      entry({}, { id: 'another' }),
      entry({}, { authors: 'Frank Herbert' }),
      entry({}, { authors: Array(21).fill('x') }),
      entry({}, { file: 'x' }),
    ]) {
      await assertFails(setDoc(mine, wrong));
    }
    await assertFails(setDoc(bookRef(as(ALICE), 'a b'), entry({}, { id: 'a b' })));
  });
});

describe('everything else', () => {
  it('is closed', async () => {
    await assertFails(getDoc(doc(as(ALICE), 'orders/1')));
    await assertFails(setDoc(doc(as(ALICE), 'orders/1'), { total: 1 }));
    await assertFails(setDoc(doc(as(ALICE), `users/${ALICE}/files/x`), { a: 1 }));
  });
});
