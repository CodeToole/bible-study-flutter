# Bible Study App (Flutter)

Universal offline-first King James Version (KJV) Bible Study App built with Flutter for **Windows ARM64 / x64 desktop**, **Web**, **Android**, **iOS**, and **macOS**.

## Features

- **Clean KJV Red-Letter Reader**: 66 books, 31,102 canonical KJV verses (`assets/kjv.json`). Words of Jesus (`‹ ›`) render in red-letter styling (`#FF7B72` in Dark Navy mode, `#9E1B1B` in Light Parchment mode) with all raw formatting markers (`‹ › ¶ [ ]`) stripped cleanly.
- **Navy + Gold Theme (Dark & Light)**: Signature deep navy & warm gold dark mode plus warm parchment light mode, persisted locally.
- **24 Highlight Colors**: Full 24-color palette matching the React web edition (preserving all existing saved highlights).
- **Bookmarks**: Separate from highlights and notes. Bookmark a single verse or multi-verse range, view all bookmarks in the Bookmarks sheet, jump straight to any bookmark, or remove it.
- **Verse Sharing with Clean USFM Links**: Generates clean links such as `https://bible-study-app-74105.web.app/bible/PRO.27.17` and ranges like `PRO.27.17-19`, with **Copy Link**, **Copy Text** (verse + reference + `(KJV)` + link), and native **Share**. Flutter Web also opens deep links like `/bible/PRO.27.17` or `#/bible/PRO.27.17-19` directly to that verse.
- **Optional Sign-In (Guest Mode)**: No account or sign-in wall required. Everything saves locally via `SharedPreferences`, with one-click JSON Backup / Restore in the Guest Mode dialog.
- **Voice Reader (TTS)**: Read the full chapter, selected verses, or highlighted verses aloud with Play/Pause/Stop, speed controls (`0.75x`–`1.75x`), and live verse highlighting via `flutter_tts` (Web Speech API on web, Windows SAPI on Windows, native TTS on mobile). *(Kokoro neural TTS is not included on Flutter due to cross-platform ONNX/WebGPU runtime overhead.)*
- **Improved Multi-Verse Selection**: Tap to select/deselect, or long-press and drag vertically across verses for continuous range selection while keeping normal scrolling smooth.
- **Study Notes, Commentary & Cleaner PDF Export**: Parse Scripture references automatically, present in Podium Mode, and export clean Navy + Gold A4 PDFs with lesson title, date, commentary, and red-letter KJV passages.
- **Teach Mode**: EasyWorship-inspired slide schedule, Simple / Full Console toggle, Quick Templates, KJV Scripture quick-add, and **Go Live** fullscreen presentation view with keyboard controls (`←` / `→` / `Space`, `B` blackout, `C` clear text, `Esc` exit).
- **Responsive Desktop Mode**: Uses a `NavigationRail` on wide desktop screens (`>= 840px`) and a `BottomNavigationBar` on mobile.

---

## Running on Windows 11 ARM64 (Snapdragon X / PowerShell)

Flutter 3.29+ supports native Windows ARM64 builds (tested with Flutter 3.50.4 / Dart 3.14.4).

### 1. Prerequisites
1. Install **Git for Windows** and **Flutter SDK (stable)** (e.g. extract to `C:\src\flutter` and add `C:\src\flutter\bin` to your `PATH`).
2. Install **Visual Studio 2022** (Community or higher) with the **"Desktop development with C++"** workload, and in **Individual components** make sure **MSVC v143 - VS 2022 C++ ARM64/ARM64EC build tools** and the **Windows 11 SDK** are checked.

### 2. Enable Windows Desktop & Run (PowerShell)
```powershell
# Clone and enter the repository
git clone https://github.com/CodeToole/bible-study-flutter.git
cd bible-study-flutter

# Enable Windows desktop support and check environment
flutter config --enable-windows-desktop
flutter doctor -v

# Fetch dependencies and run natively on Windows ARM64
flutter pub get
flutter run -d windows
```

### 3. Build a Standalone Release `.exe` (PowerShell)
```powershell
flutter build windows --release
```

On Windows ARM64, the release bundle and executable are written to:
```text
build\windows\arm64\runner\Release\bible_study_app.exe
```
*(On x64 Windows machines, the output path is `build\windows\x64\runner\Release\bible_study_app.exe`.)*

---

## Running on the Web (Browser Fallback)

You can also run the Flutter app directly in Microsoft Edge or Chrome on any Windows laptop:

```powershell
flutter pub get
flutter run -d edge
# Or build a static web bundle:
flutter build web --release --no-wasm-dry-run
```
