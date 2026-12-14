# DocVault – Personal Document Manager (Flutter, Android, 100% on-device)

No Firebase, no server, no internet needed. Accounts, documents and metadata are stored in the app's private storage.

## Build (Windows cmd)
```
cd DocVault
flutter create --platforms=android --org com.docvault --project-name docvault .
del test\widget_test.dart
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
APK: `build\app\outputs\flutter-apk\app-release.apk`  ·  Install: `adb install build\app\outputs\flutter-apk\app-release.apk`

No extra Android permissions are required (system file picker, photo picker, camera intent and "Save as" are used).
Requires Flutter ≥ 3.27, Android SDK + JDK 17.

## Behaviour and limits
- Accounts are local to this phone. Forgot password uses the one-time **recovery code** shown at sign-up
  (there is no email). Lose both password and code and the account cannot be recovered.
- **No backup / no sync.** Uninstalling or clearing app data deletes all documents. Reinstalling or switching phones does not restore them.
- In-app preview: PDF (zoom, paging), images (pinch zoom), TXT/CSV/MD/JSON/XML (first 1 MB). Office files are not rendered;
  the viewer says so and offers Open with / Download / Share.
- "Download" saves a copy anywhere you choose via the system Save dialog (reads the file into memory, so very large files may be slow).
- Camera captures a photo and stores it as JPG (no edge detection). Max file size 100 MB. Duplicate = same name + size.
- There is no login attempt lockout.
