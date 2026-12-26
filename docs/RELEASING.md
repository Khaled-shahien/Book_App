# Releasing

Steps that need an account, a key or a decision. The code side is done.

## Before the first store release

1. **Deploy the Firestore rules.** Until then books are kept on the phone only,
   and the Account page says so.

   ```bash
   firebase deploy --only firestore:rules --config firebase.emulator.json --project <project>
   ```

2. **Choose real app ids** in place of `com.example.book_app` (Android) and
   `com.example.bookApp` (iOS). Stores refuse `com.example`, and an id cannot be
   changed after the first release. Register both in Firebase and download new
   configuration files.
3. **Create the Android upload key**, copy `android/key.properties.example` to
   `android/key.properties` and fill it in. Neither file may be committed.
   Without a key a release build is signed with the debug key, which Google Play
   refuses.
4. **iOS:** set your team in Xcode and add `Runner/PrivacyInfo.xcprivacy` to the
   Runner target. The answers in App Store Connect must match it.
5. **Store forms:** a privacy policy, the data safety form (email, name and the
   library, all for app functionality, deletable in the app under Account), and
   the address for account deletion.
6. **Firebase App Check** for Firestore and Authentication.
7. **Open Library** asks apps with many users to identify themselves and allows
   them more requests in return: see https://openlibrary.org/developers/api.

## Building

```bash
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols
flutter build ipa --release --obfuscate --split-debug-info=build/symbols
```

Keep `build/symbols`: crash reports cannot be read without it. To receive
reports, set `AppLogger.errorReporter` in `main()`.

## CI

`GOOGLE_SERVICES_JSON_B64` (the base64 text of `google-services.json`) gives the
bundle built by CI its accounts. It is built without the secret too, only
without accounts.
