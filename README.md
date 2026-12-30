# GeoPhoto Cloud — SSW3401 Lab Tasks 1–4

A Flutter mobile application following **Apple Human Interface Guidelines (iOS 18+)** that combines:
- **Lab Task 1:** Camera capture, asynchronous GPS telemetry, live GPS stream, runtime permission handling, offline local caching (`SharedPreferences` + `path_provider`), and GitHub Actions CI/CD to Firebase App Distribution.
- **Lab Task 2 (Option B — 100% Free Spark Plan):** Reactive Firebase Email/Password Authentication (`userChanges()`), Cloud Firestore real-time CRUD (`geo_logs` collection), async loading states, and user-friendly error handling.
- **Lab Task 3 (`lab-task-3` branch):** Stateful multi-question **Interactive Quiz** engine with answer verification, persisted best score, score summary & clean reset, plus an accessible **Text-to-Speech (TTS)** module powered by `flutter_tts` with Play/Pause/Stop controls, Speech Rate / Pitch / Volume sliders, word-by-word highlight, and proper `dispose()` lifecycle cleanup.
- **Lab Task 4 (`lab-task-4` branch):** Hardware **Vibration & Haptics** (`vibration` + native `HapticFeedback`), live **Step Counter Sensor** (`pedometer` + `permission_handler` `ACTIVITY_RECOGNITION`), hardened owner-based **Firestore & Cloud Storage Security Rules**, and signed + obfuscated Android release bundles (`.aab` / `.apk`).

- **Course:** SSW3401 Mobile Application Development
- **Student:** Ping Wenchao (`226969`)
- **Android Package:** `com.upm.pingwenchao.lab_task_1_pingwenchao_226969`

---

## Lab Task 2 Features (Firebase Auth + Cloud Firestore CRUD)

1. **Reactive Firebase Authentication Gateway (`lib/pages/auth_page.dart`, `lib/services/auth_service.dart`):**
   - Email/Password registration (with Display Name), sign-in, password reset email, and sign-out.
   - `AuthGate` listens to `FirebaseAuth.instance.authStateChanges()` so UI transitions automatically on login/logout without manual navigation or refresh.
   - Displays the authenticated user's **Firebase UID** (with one-tap copy) to verify against Firebase Authentication Console.
2. **Real-Time Cloud Firestore CRUD (`lib/pages/cloud_feed_page.dart`, `lib/services/firestore_service.dart`):**
   - Streams user-scoped documents in real time from the `geo_logs` collection via `StreamBuilder`.
   - Supports full **Create**, **Read (real-time stream)**, **Update**, and **Delete** operations, plus category filters and one-tap sync from Lab 1's GeoPhoto tab.
3. **Async States & Error Handling:**
   - Displays `CupertinoActivityIndicator` loading spinners during auth submission, Firestore stream loading, create/update writes, and deletes.
   - Maps `FirebaseAuthException` and `FirebaseException` codes to clear, non-crashing banners and floating pill notifications.

---

## Lab Task 3 Features (Interactive Quiz & Text-to-Speech)

1. **Interactive Knowledge Quiz (`lib/models/quiz_question.dart`, `lib/pages/quiz_page.dart`):**
   - 8 structured SSW3401 questions covering Flutter State, Hardware Sensors, Local Storage, Cloud Media, Firebase Auth, Firestore CRUD, Layout, and Async patterns.
   - Smooth index progression with `LinearProgressIndicator`, topic & live score pills, answer verification with explanations, bounds-safe completion, persisted best score (`SharedPreferences`), full Answer Review, and instant zero-residual **Retake Quiz** reset.
   - Built-in **Read Aloud / Stop** narration on each question and quick jump button into the TTS Studio.
2. **Text-to-Speech Studio (`lib/pages/tts_page.dart`):**
   - Integrates `flutter_tts` with **Speak (Play)**, **Pause**, and **Stop** controls.
   - Live **Speech Rate (`0.10x–1.00x`)**, **Voice Pitch (`0.50–2.00`)**, and **Volume (`0%–100%`)** sliders, plus locale selector and 4 quick narration presets.
   - Real-time word-by-word spoken progress highlighting and full `dispose()` cleanup (`_flutterTts.stop()`, `_textController.dispose()`).
3. **Lifecycle Management (`lib/pages/authenticated_shell.dart`):**
   - Switching away from the **Quiz** or **TTS** tab (or popping the pushed TTS Studio route) unmounts the screen and triggers `dispose()`, stopping audio immediately.

---

## Lab Task 4 Features (Device Sensors, Security Rules & Production Release)

1. **Sensors Hub (`lib/pages/sensors_hub_page.dart`):**
   - Clean 5th bottom navigation tab (`Sensors`) with an Apple sliding segmented control switching between **Haptics & Vibration** and **Step Counter** (unmounting the inactive view so `dispose()` cancels active vibrations and sensor streams immediately).
2. **Vibration & Haptics (`lib/pages/haptics_vibration_page.dart`):**
   - Hardware capability checks (`hasVibrator`, `hasAmplitudeControl`, `hasCustomVibrationsSupport`).
   - 5 native Flutter `HapticFeedback` triggers (`lightImpact`, `mediumImpact`, `heavyImpact`, `selectionClick`, `vibrate`).
   - Custom motor duration (`100–1500 ms`) and amplitude (`32–255`) sliders, 3 custom pulse patterns (`Double Alert`, `Heartbeat`, `SOS Morse`), 2 built-in `VibrationPreset`s (`quickSuccessAlert`, `progressiveBuzz`), and `Vibration.cancel()`.
3. **Step Counter Sensor (`lib/pages/pedometer_page.dart`):**
   - Requests runtime `ACTIVITY_RECOGNITION` (Android) / `Permission.sensors` (iOS) via `permission_handler`, including `openAppSettings()` when permanently denied.
   - Streams `Pedometer.stepCountStream` (boot baseline delta → Session Steps, Est. Distance, Est. Burn + Reset Session) and `Pedometer.pedestrianStatusStream` (`WALKING` / `STOPPED` / `UNKNOWN`) with graceful unavailable-sensor fallbacks and subscription cleanup in `dispose()`.
4. **Hardened Owner-Based Firebase Security Rules:**
   - Tracked in [`firestore.rules`](firestore.rules) and [`storage.rules`](storage.rules): authenticated owners can only read/create/update/delete their own `geo_logs` documents and `users/{userId}` records/files; all other paths default to deny.
5. **Signed & Obfuscated Release Builds:**
   - `android/app/build.gradle.kts` reads gitignored `android/key.properties` for release signing (and GitHub Actions injects the same keystore via repository secrets).
   - Build commands:
     ```bash
     flutter build appbundle --release --obfuscate --split-debug-info=build/app/outputs/symbols
     flutter build apk --release --obfuscate --split-debug-info=build/app/outputs/symbols
     ```

---

## Firebase Console Setup (Reuse Existing Project)

1. Open your existing Firebase project (`lab-task-1-pingwenchao-226969`) in Firebase Console.
2. Go to **Project Settings → Your apps → Android (`com.upm.pingwenchao.lab_task_1_pingwenchao_226969`)** and download `google-services.json` into `android/app/google-services.json`.
3. Go to **Authentication → Sign-in method** and enable **Email/Password**.
4. Go to **Firestore Database → Create database** (Standard / Spark free tier) and set Security Rules so authenticated users can read/write their own `geo_logs` documents:
   ```javascript
   rules_version = '2';
   service cloud.firestore {
     match /databases/{database}/documents {
       match /geo_logs/{docId} {
         allow create: if request.auth != null && request.resource.data.uid == request.auth.uid;
         allow read, update, delete: if request.auth != null && resource.data.uid == request.auth.uid;
       }
     }
   }
   ```

---

## Local Verification

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter run
```
