# Keeply Notes (Mindcue Notes)

A secure, **offline-first** mobile note-taking application built with Flutter. Designed for organizing thoughts into multi-level hierarchical folders, writing rich-text notes with encrypted media attachments, scheduling flexible reminders, and syncing seamlessly across devices via **end-to-end encrypted Google Drive** storage.

---

## Key Features

- **Offline-First & Encrypted Local Storage**
  - All notes, folders, reminders, and attachments are stored locally in a Drift (SQLite) database encrypted with **SQLCipher (AES-256)**.
  - Media attachments are encrypted on disk as binary blobs.

- **Rich Text Editor & Attachments**
  - Powered by `flutter_quill` (Delta JSON format) supporting headings, lists, checklists, inline formatting, and image attachments.

- **Multi-Level Hierarchical Folders**
  - Arbitrary nesting depth with recursive SQLite CTE queries (`WITH RECURSIVE`) for viewing notes across folder subtrees.
  - Move notes between folders or root with `MoveNoteDialog`.

- **Biometric & PIN Protection**
  - Lock individual notes or entire folders using system biometrics (Fingerprint / Face ID) or device PIN/Passcode via `local_auth`.
  - Protected items are isolated from general lists and global search until the session is unlocked.

- **Advanced Reminders Engine**
  - Primary reminders with flexible recurrence (`none`, `daily`, `weekly`, `monthly`, `yearly`, or custom day intervals).
  - Up to **10 secondary (sub-)reminders** per note (`offset_minutes` or `exact_time`).
  - Native exact alarms on Android and local notifications on iOS, automatically rescheduled after device reboot or cloud sync.

- **Zero-Knowledge End-to-End Encrypted Google Drive Sync**
  - Item-level differential sync with **Last-Write-Wins (LWW)** conflict resolution using UTC timestamps and tombstone deletion flags.
  - Stored in your private, hidden Google Drive `appDataFolder` — invisible to other apps and inaccessible to the developer.
  - Encryption keys are derived deterministically on-device via `HKDF-SHA256` from your Google account identity (no extra master password required).

- **Minimalist Light & Dark UI**
  - Clean, content-first Material 3 interface with warm accents, pinned notes, and instant global search with quick filters (Pinned, Has Reminders).

---

## Tech Stack

| Layer | Technology |
|---|---|
| **Framework** | Flutter (Dart `>=3.0.0 <4.0.0`) |
| **Database** | Drift + `sqflite_sqlcipher` (AES-256) |
| **Rich Text** | `flutter_quill` + `image_picker` |
| **Security & Crypto** | `local_auth`, `flutter_secure_storage`, `encrypt`, `crypto` (HKDF-SHA256, AES-256-GCM) |
| **Notifications** | `flutter_local_notifications`, `timezone`, `flutter_timezone` |
| **Cloud Sync** | `google_sign_in`, `googleapis` (Drive `appDataFolder`) |

---

## Project Structure

The codebase follows a feature-first Clean Architecture (`data` / `domain` / `presentation`):

```text
lib/
├── core/
│   ├── constants/        # App colors, constants
│   ├── database/         # Drift database, tables, SQLCipher opener
│   ├── services/         # Local notification service
│   ├── theme/            # Light/Dark themes & theme toggle
│   └── utils/            # Logger and shared helpers
├── features/
│   ├── folders/          # Hierarchical folders, CTE queries, protection
│   ├── notes/            # Note CRUD, Quill editor, attachments, search
│   ├── reminders/        # Primary & sub-reminders, recurrence calculator
│   └── sync/             # Google Sign-In, HKDF key derivation, DriveSyncService
└── main.dart
```

---

## Getting Started

### Prerequisites

- Flutter SDK (`>=3.0.0 <4.0.0`)
- Android Studio / JDK 17+ (for Android builds)
- Xcode (for iOS builds)
- A Google Cloud project with **Google Drive API** enabled and OAuth 2.0 Client ID configured (`drive.appdata` scope) for sync functionality.

### Installation & Running

1. **Clone the repository:**
   ```bash
   git clone https://github.com/D1fferr/keeply-notes.git
   cd keeply-notes
   ```

2. **Install dependencies:**
   ```bash
   flutter pub get
   ```

3. **Generate Drift database code (if modified):**
   ```bash
   dart run build_runner build --delete-conflicting-outputs
   ```

4. **Run the app:**
   ```bash
   flutter run
   ```

### Running Tests

```bash
flutter test
```

### Building for Release

```bash
# Android APK
flutter build apk

# Android App Bundle (Google Play)
flutter build appbundle
```

---

## Privacy & Security

- **Local-first:** Your data lives on your device by default. Cloud sync is strictly opt-in.
- **Zero-knowledge cloud:** Before leaving your device, notes, folders, and attachments are encrypted locally. Neither Google nor the app developer can read your synced data.
- **No external servers:** Sync communicates directly between your device and your personal Google Drive `appDataFolder`.
