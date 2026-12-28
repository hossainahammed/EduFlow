# EduFlow — Resilient Offline-First Student Learning App

EduFlow is a production-grade Flutter mobile application designed for students studying on unstable or intermittent internet connections. Built with a **Feature-First Architecture**, **GetX**, **`http`**, and **`sqflite`**, EduFlow prioritizes uninterrupted study, zero progress loss, clear course navigation, and graceful recovery over feature bloat.

---

## Business Challenges Addressed

| Student / Business Challenge | How EduFlow Solves It |
|---|---|
| **Unstable internet connections** | Local-first SQLite cache (`sqflite`), incremental delta sync (`GET /sync/pull`), adaptive **HLS** video streaming (with direct-stream fallback), **HTTP `Range` (`206`) resumable offline downloads**, and offline catalog search/filtering. |
| **Unexpected interruptions & lost progress** | **Single-flight `Completer` lock** on `/auth/refresh` (prevents single-use refresh token reuse from terminating sessions during concurrent `401`s), **local-first lesson progress saving** (every 12s, on pause, app background, and completion) synced via `PUT /lessons/{id}/progress` + `/sync/push` outbox queue, silent **`401 MEDIA_URL_EXPIRED` stream refresh**, and **server-clock synced quiz timer** with local draft + server answer auto-save. |
| **Hard to navigate & access purchased content** | Dedicated **Student Home** with top **Continue Learning** hero card, learning KPI stats, compact **My Learning** progress cards, verified WebView checkout (`GET /orders/{id}` before unlock), and **My Orders** purchase history recovery. |
| **Unexpected errors & high support load** | Unified `ErrorMapper` handling `401`, `422`, `429 Retry-After`, `5xx`, timeouts, and offline states; friendly `ErrorStateView` with one-tap **copyable Support Reference (`X-Request-Id`)**; active device session management (`GET/DELETE /auth/sessions`). |

---

## Architecture & Tech Stack

- **State Management, DI & Routing:** `get` (GetX — Controllers, `InitialBinding`, `GetPage`)
- **Networking:** `http` wrapped in custom `ApiClient` (proactive token refresh, single-flight refresh lock, exponential backoff retries, `429 Retry-After`, color-coded debug logging)
- **Offline Storage:** `sqflite` (`courses`, `lessons`, `enrollments`, `lesson_progress`, `sync_outbox`, `offline_downloads`, `quiz_drafts`, `sync_meta`) + `flutter_secure_storage` (encrypted tokens)
- **Media & Content:** `video_player`, `chewie` (HLS + local file), `just_audio` (Audio podcasts + local file), `flutter_markdown_plus` (offline-cached articles), `cached_network_image`
- **Payments:** `webview_flutter` (intercepts `/payments/result`, verifies server order status via `GET /orders/{id}`)

### Folder Structure
```text
lib/
├── main.dart
├── app/
│   ├── bindings/        # Permanent GetX dependency graph
│   ├── routes/          # Named routes & GetPages
│   └── theme/           # Material 3 theme & color palette
├── core/
│   ├── constants/       # API endpoints & runtime constants
│   ├── errors/          # ApiException & ErrorMapper
│   ├── network/         # http ApiClient, ApiLogger, ConnectivityService
│   ├── storage/         # SecureTokenStorage, AppDatabase, LearningDao
│   ├── sync/            # SyncService (pull cursor loop + push outbox & conflict merge)
│   └── widgets/         # OfflineBanner, SyncStatusPill, ErrorStateView
└── features/
    ├── auth/            # Register, Login, Forgot/Reset Password, Splash bootstrap
    ├── home/            # Student Home Dashboard & 4-tab MainShell
    ├── courses/         # Catalog search/filter, Course Detail, offline-capable Enroll
    ├── payments/        # Verified WebView Checkout & Order History
    ├── player/          # HLS Video, Audio Podcast, Markdown Article & Progress Sync
    ├── downloads/       # HTTP Range (206) resumable offline downloads & Sync Queue tab
    ├── quizzes/         # Server-clock Exam Runner, auto-save, ATTEMPT_CLOSED recovery
    └── profile/         # Profile edit, Password change, Active Device Sessions
```

---

## Running the Application

### Prerequisites
- Flutter SDK `>= 3.38.0` (Dart SDK `^3.10.7`)
- Android Studio / Android Emulator or physical Android device (API 21+)

### Setup & Run
```bash
git clone https://github.com/hossainahammed/EduFlow.git
cd EduFlow
flutter pub get
flutter run
```

### Run Automated Tests & Static Analysis
```bash
flutter analyze
flutter test
```

### Build Release APK
```bash
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk
```

---

## Testing Guide (How to Verify Key Scenarios)

1. **Account Creation / Login:** Register a fresh student account directly inside the app (or sign in with an existing student account).
2. **Offline Catalog & Sync:** Wait for the top-right **Synced** pill → toggle **Airplane Mode ON** → notice the calm **Offline mode** banner while Home, Explore search/filters, and cached lessons remain usable.
3. **Zero Progress Loss:** Open a course (e.g., *Flutter for Beginners* or *Long Lecture Test*) → play a video → pause or toggle Airplane Mode → notice progress saves locally (`Saved offline (queued)`) and appears in **Downloads → Offline Sync Queue** → restore internet to watch it auto-sync!
4. **Resumable Offline Download:** Inside any video/audio lesson, tap **Download** → tap **Pause** mid-download → tap **Resume** (resumes from exact byte offset via HTTP `Range 206`) → enable Airplane Mode → play from the **Downloads** tab!
5. **Verified Paid Course Checkout:** Open **Offline-First Apps (৳500)** → tap **Unlock Course** → complete mock checkout in WebView → observe server-side `GET /orders/{id}` verification and automatic course unlock.
6. **Resilient Exam / Quiz:** Open an enrolled course's quiz → answer questions (auto-saved locally & to server) → close and reopen the quiz to verify attempt resume and server-synced countdown.

---

## Intentional Scope Decisions

To deliver maximum reliability for the core student learning loop within the timeframe, **Admin/Instructor management APIs** (`Users`, course/lesson authoring, instructor revenue dashboard) and secondary social features (`Course chat`, `Reviews`, `Certificates`, `FCM push`, `Google Sign-In`) were intentionally scoped out for Phase 2.
