# Android FTP Server — Flutter + Java source prototype

This repository implements an **Android-only source prototype** based on the attached 559-line requirements document. It contains a Flutter
Material 3 app and a native Java foreground FTP/explicit-FTPS server. It has **not been built or device-tested** in this environment:
Flutter, Gradle, and the Android SDK are not installed here. Do **not** distribute the app as a production-ready FTP server before the
security and interoperability test plan has been completed.

## Build with Flutter

Requirements: Flutter **3.44+** (AGP 9 compatibility) with Dart 3.5+, JDK 17, Android SDK Platform **API 37**, and Android build tools. From
the project directory:

```bash
# Generate the Flutter platform bootstrap files (notably the Gradle wrapper and local config).
# Existing native source and Gradle configuration should be preserved; if flutter create
# asks to overwrite any file, answer No.
flutter create --platforms=android --org=com.example .
# Confirm android/gradle/wrapper/gradle-wrapper.properties still points to Gradle 9.3.1.
flutter pub get
flutter run
# Or build an APK after integration testing:
flutter build apk --release
```

This project is configured for Android Gradle Plugin 9.1.1, Gradle 9.3.1, and Flutter's AGP 9 compatibility flags (`android.newDsl=false`,
`android.builtInKotlin=false`). These should be verified against the exact Flutter version installed.

The package is `com.example.ftp_server`. Replace this placeholder package ID, add signed release credentials, and supply required Play
Console policy disclosures before publishing. Dependencies are declared in `pubspec.yaml` and `android/app/build.gradle`. Android's
local-network permission is requested only on API 37+; notifications are requested on API 33+. The target SDK is 37. Android
foreground-service type is `connectedDevice` (requires `CHANGE_NETWORK_STATE` declared).

## Connect

1. On first launch acknowledge the privacy notice; choose a port (default **2121**), set the user/password (or select anonymous access), and
   grant permissions when asked.
2. Pick at least one folder using Android's system file picker. Files/folders appear at virtual FTP paths such as `/Pictures/IMG_0001.jpg`.
   Writable folders are required for uploads; individually selected files are read-only.
3. Join Wi-Fi or enable a hotspot, and start the server. The Dashboard will show an address such as `ftp://192.168.1.24:2121` (actual IP
   depends on the network).
4. Connect from FileZilla or WinSCP with standard FTP and passive mode. For FTPS, import a **PKCS#12 (`.p12`/`.pfx`) server certificate with
   its private key**, enter the certificate password, enable explicit FTPS and restart. Use **explicit FTP over TLS**, not implicit FTPS,
   and verify the certificate on the client.
5. Stop the server from the persistent foreground notification or Dashboard.

**Security:** Ordinary FTP exposes passwords and file contents to anyone able to observe traffic. It is only appropriate on trusted local
networks. With FTPS enabled, the server requires TLS on control and data connections. The backend rejects nonlocal clients and mismatched
data peers. No Android broad-storage permission is requested.

## Implemented in this source (requires verification on devices)

- Five Flutter pages: Dashboard, Server, Devices, Logs, Settings; welcome splash; setup; privacy notice; About; Free/Pro paywall.
- English, Azerbaijani, Turkish and Russian **core** labels; Material 3 light/dark/system theme; date/time display preferences; PIN verifier
  using PBKDF2 and secure storage.
- MethodChannel commands and EventChannel snapshots and transfer events; Flutter SharedPreferences, secrets in Flutter secure storage.
- Native foreground service, sticky notification with Stop action, IP change polling, `START_NOT_STICKY` (no unattended restart with
  forgotten credentials).
- Free-tier enforcement: **2** concurrent clients, 2 concurrent transfers; authenticated upload/download, anonymous read-only, no
  deletion/rename/create commands.
- Native socket FTP: USER/PASS, FEAT, PWD, CWD, CDUP, SYST, TYPE, STRU, MODE, PASV/EPSV, PORT/EPRT, LIST/NLST/MLSD, SIZE, MDTM, RETR, STOR,
  REST for **download**, NOOP, QUIT, AUTH TLS, PBSZ, PROT, etc.
- TLS initialized from user-supplied PKCS#12 key store. Connected peers are checked against the control socket IP. Failed-login throttling (
  5 failures -> 5-minute block).
- Scoped Storage Access Framework sharing, virtual share aliases, normalized paths, separate upload staging and finalization, concurrent
  share-list updates.
- SQLite sessions, transfers and activity logs; pagination, search, clear and 7/30/90-day cleanup.
- Pro purchase buttons disabled; `checkUserActivation()` always returns false until proper verified billing integration. **No local boolean
  enables Pro.**

## Not complete / not production-ready

The specification is broader than this first source prototype. This version does **not** yet implement: resumed **uploads** (download resume
is implemented), IP allow/block CIDR management UI, comprehensive FTP operation policy matrices, multiple FTP users, file-overwrite
policies, upload-size/speed limits, multiple profiles, scheduling, full log exports/filtering, auto-start at boot, app permission-revocation
recovery flow, complete translation of all helper/error strings, session-wide transfer speed/elapsed-time measurements, disk-space checks,
database migration test coverage, and verified Play Billing. Transfer success on unusual SAF providers or files above 4 GB has **not** been
tested. The UI may show server startup errors only after the service reports them. These are meaningful gaps, not merely feature flags.

## Test plan

- Build/debug on physical Android 12, 13, 14, 15, 16 and 17 devices (targeting API 37), in both Wi-Fi-client and hotspot modes. Test
  permission grant/denial, notification stop, app background/lock, reconnect and network changes.
- Use FileZilla and WinSCP. Test login success/failure, anonymous read-only, passive/active data channels, Unicode filenames, directory
  listing, multiple simultaneous clients, upload/download and interrupted transfers.
- Test explicit FTPS with a real PKCS#12 certificate, TLS1.2/1.3, data protection and client certificate validation; verify that FTP without
  TLS is rejected when FTPS is enabled.
- Test path traversal (`..`, backslash, malicious file names), root-escape attempts, data endpoint spoofing, upload collisions, storage
  permission revocation, low disk space and malformed commands.
- Verify log retention, Unicode and long file paths, data sizes >4GB, failed login blocks and service behavior under battery restrictions.

A pure-Java path-normalization unit test is included and was run successfully using the available JDK:

```bash
mkdir -p .java-test-build
javac -d .java-test-build android/app/src/main/java/com/example/ftp_server/PathPolicy.java test/PathPolicyTest.java
java -cp .java-test-build com.example.ftp_server.PathPolicyTest
```

## Architecture

- `lib/main.dart` — app theme, splash, navigation and lifecycle
- `lib/app_state.dart` — typed share/client model, channels, preferences, credential and PIN handling
- `lib/screens.dart` — setup, privacy and app screens
- `lib/strings.dart` — language maps
- `android/app/src/main/java/com/example/ftp_server/MainActivity.java` — method/event-channel bridge, system permission and file pickers
- `FtpService.java` — foreground service and notification
- `FtpServer.java` — native listener, admission control, client tracking
- `FtpSession.java` — FTP protocol and data transfer state machine
- `SafVfs.java`, `PathPolicy.java` — scoped SAF-backed virtual filesystem and path canonicalization
- `DbHelper.java` — SQLite schema and queries
- `ServerConfig.java`, `NativeEvents.java` — parsing and activity-agnostic event relay

Nothing in this package includes passwords, private keys, purchase entitlements, or user-specific file URIs. Never check certificates or
production secrets into source control.
