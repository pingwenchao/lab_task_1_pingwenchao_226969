# GeoPhoto Cloud — SSW3401 Lab Task 1 & Lab Task 2

A Flutter mobile application following **Apple Human Interface Guidelines (iOS 18+)** that combines:
- **Lab Task 1:** Camera capture, asynchronous GPS telemetry, live GPS stream, runtime permission handling, offline local caching (`SharedPreferences` + `path_provider`), and GitHub Actions CI/CD to Firebase App Distribution.
- **Lab Task 2 (Option B — 100% Free Spark Plan):** Reactive Firebase Email/Password Authentication (`authStateChanges()`), Cloud Firestore real-time CRUD (`geo_logs` collection), async loading states, and user-friendly error handling.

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
