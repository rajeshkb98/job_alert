# Job Alerts (Android) - test build

## Get the APK (no installs needed)
1. Create a free GitHub repo, upload everything in this folder (keep the .github folder).
2. Open the repo > Actions > "Build APK" > Run workflow. Wait ~5-8 min.
3. Open the finished run > Artifacts > download job-alerts-apk, unzip, copy app-release.apk to your phone and install (allow "install unknown apps").

## Build on your own PC instead
Install Flutter + Android Studio, then in this folder:
  flutter create --platforms=android --org com.jobalerts --project-name job_alerts .
  copy src\main.dart lib\main.dart
  flutter pub add http shared_preferences url_launcher
  (add INTERNET permission + android:usesCleartextTraffic="true" to android/app/src/main/AndroidManifest.xml)
  flutter build apk --release

## Feed it your Job Fetcher data
  python server\server.py "C:\path\to\jobs.json"
In the app: Settings icon > enter http://<PC-IP>:8000/jobs (same Wi-Fi). Without a server the app shows 2 sample jobs.

## Phase 2 (before Play Store)
Online backend, Firebase push notifications, proper app icon, signed .aab, privacy policy.
