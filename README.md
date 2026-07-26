# 📝 AI Offline Notepad

Aplikasi catatan **offline-first** berbasis Flutter dengan integrasi AI (Google Gemini) untuk membantu membuat judul otomatis, merangkum, merapikan teks, dan tanya-jawab berdasarkan isi catatan — dibangun dengan **Clean Architecture**.
[![Download APK](https://img.shields.io/badge/Download-APK-brightgreen?style=for-the-badge&logo=android)](https://github.com/aqilahdaffa8/ai_offline_notepad/releases/download/v1.0.0/app-release.apk)

---

## ✨ Fitur

- 📴 **Offline-first** — semua catatan tersimpan lokal menggunakan [Hive](https://pub.dev/packages/hive), tidak butuh internet untuk baca/tulis catatan.
- 🤖 **AI Assistant** (butuh koneksi internet) via Google Gemini:
  - Generate judul otomatis dari isi catatan
  - Rangkum catatan panjang jadi bullet points
  - Rapikan tata bahasa & struktur teks
  - Tanya-jawab berdasarkan konteks catatan
- 📄 **Import & Export** — dukung file lokal dan ekspor ke PDF
- 📤 **Share** catatan langsung ke aplikasi lain
- 🌗 **Dark & Light mode** — otomatis mengikuti tema sistem HP
- 🔍 **Pencarian & filter** catatan
- 🎨 Splash screen custom

---

## 🛠️ Tech Stack

| Kategori | Package |
|---|---|
| State Management | `flutter_bloc`, `equatable` |
| Dependency Injection | `get_it` |
| Local Database | `hive`, `hive_flutter` |
| AI Integration | `google_generative_ai` (Gemini API) |
| File I/O | `file_picker`, `path_provider`, `pdf`, `share_plus` |
| Environment Config | `flutter_dotenv` |
| Splash Screen | `flutter_native_splash` |
| Utilities | `intl`, `uuid` |

Arsitektur mengikuti prinsip **Clean Architecture** dengan 3 layer per fitur:

```
lib/
├── core/                      # Shared: constants, theme, error handling, utils
├── features/
│   └── notes/
│       ├── data/              # Datasources, models, repository implementation
│       ├── domain/             # Entities, repository interfaces (abstraksi)
│       └── presentation/       # BLoC, pages, widgets (UI)
├── injection_container.dart    # Service locator (GetIt)
└── main.dart
```

---

## 🚀 Getting Started

### Prasyarat

- [Flutter SDK](https://docs.flutter.dev/get-started/install) `>=3.2.0`
- Android Studio / VS Code dengan plugin Flutter
- Akun Google untuk membuat API Key Gemini

### 1. Clone repository

```bash
git clone https://github.com/username/ai_offline_notepad.git
cd ai_offline_notepad
```

### 2. Install dependencies

```bash
flutter pub get
```

### 3. Setup API Key Gemini

Buat file `.env` di root project (sejajar dengan `pubspec.yaml`), isi dengan API key kamu dari [Google AI Studio](https://aistudio.google.com/):

```env
GEMINI_API_KEY=your_api_key_here
```

> ⚠️ File `.env` sudah masuk `.gitignore` — **jangan pernah commit API key asli ke repository.** Gunakan `.env.example` sebagai referensi format.

### 4. Generate Hive TypeAdapter (jika ada perubahan model)

```bash
dart run build_runner build --delete-conflicting-outputs
```

### 5. Jalankan aplikasi

```bash
flutter run
```

---

## 📦 Build APK

**Release APK (universal):**
```bash
flutter build apk --release
```

**Release APK per arsitektur CPU (ukuran lebih kecil):**
```bash
flutter build apk --release --split-per-abi
```

Hasil build ada di `build/app/outputs/flutter-apk/`.

> ℹ️ Build di atas menggunakan signing key debug bawaan Flutter — cocok untuk penggunaan pribadi/testing. Untuk publish ke Google Play Store, diperlukan setup keystore & signing config terpisah.

---

## 📁 Struktur Environment

| File | Fungsi |
|---|---|
| `.env` | API key & konfigurasi sensitif (tidak di-commit) |
| `.env.example` | Template `.env` tanpa key asli (aman di-commit) |

---

## 🤝 Kontribusi

Pull request dipersilakan. Untuk perubahan besar, buka issue terlebih dahulu untuk mendiskusikan apa yang ingin diubah.

---

## 📄 Lisensi

Belum ditentukan — tambahkan file `LICENSE` sesuai kebutuhan (MIT, Apache 2.0, dll).
