# AC-02 Health & Workout Planner — Mobile App (Flutter)

Bagian mobile app dari capstone AC-02 Personalized Health & Workout Planner, tim A25-CS034 (Kelompok 8).

## Desain Figma

[Healthmaxxing - Health care app](https://www.figma.com/design/kWUcsjUwTxv1BS9xlygtWZ/Healthmaxxing---Health-care-app?node-id=1-131&p=f&t=PybvtPKitXQORiRx-0)

## Cara Setup Project

1. Pastikan Flutter SDK sudah terpasang (`flutter --version`).
2. Clone repository:
   ```
   git clone https://github.com/aberoberoicikiwir-ux/ac02-healthplanner-mobile.git
   cd ac02-healthplanner-mobile/mobile_app
   ```
3. Pasang dependency:
   ```
   flutter pub get
   ```
4. (Jika `app_database.g.dart` belum ada) generate kode Drift:
   ```
   dart run build_runner build
   ```

## Cara Menjalankan Aplikasi

1. Jalankan backend lebih dulu dari folder `backend/` (lihat `backend/README.md`):
   ```
   npm run dev
   ```
2. Nyalakan emulator Android (atau hubungkan device fisik).
3. Dari folder `mobile_app`, jalankan:
   ```
   flutter run
   ```
4. Login memakai akun backend. Untuk demo: `klien_demo` / `demo12345`.
   Akun `pt_demo` ditolak karena aplikasi ini khusus klien.

Alamat backend default: `https://healthmaxxing-api.onrender.com/api` (server publik).
Untuk pengembangan lokal, ubah lewat **Profil > Alamat Server**:
- Android Emulator: `http://10.0.2.2:3000/api`
- HP fisik: `http://<IP-LAN-laptop>:3000/api`

Build debug mengizinkan HTTP polos (`usesCleartextTraffic`) dan sudah meminta izin INTERNET.

## Fitur yang Sudah Diimplementasikan

- Login ke backend asli (JWT disimpan aman), akun non-klien ditolak, sesi otomatis logout saat token kedaluwarsa
- Health Profile: cek otomatis, isi profil lengkap, edit profil, dan pilih PT
- Today's Target: target langkah/air/kalori, catat langkah/air/berat harian
- Workout Plan: rencana dari PT (hari + kategori), tandai selesai (tersinkron ke server), tambah latihan lokal, hapus latihan lokal, tarik-ke-bawah untuk refresh
- Meal Plan: menu per hari, tandai makanan sudah dimakan (tersinkron ke server)
- Progres: grafik berat badan dan langkah harian
- Insight AI: feedback mingguan dari rencana yang disetujui PT + daftar pengingat
- Tanya Coach: chat AI dengan persona PT gym, riwayat per akun, maksimal 20 pertanyaan/hari
- Offline-first: semua data terakhir tetap tampil saat offline; perubahan lokal dikirim saat sinkron
- Bottom Navigation 4 tab: Today's Target, Progres, Insight AI, Profil
- **Pedometer**: langkah otomatis dari sensor perangkat (izin `ACTIVITY_RECOGNITION`), dengan fallback input manual bila izin ditolak atau sensor tidak tersedia
- **Kunci biometrik**: buka aplikasi dengan sidik jari/wajah, fallback ke PIN/pola perangkat

## Task 9: Local Storage & Data Persistence

Data dipisahkan ke penyimpanan yang sesuai dengan jenisnya:

| Jenis data | Penyimpanan | Isi di aplikasi ini | File |
|---|---|---|---|
| Data terstruktur | **Drift** (SQLite) | Latihan, menu, target, log harian, cache profil, notifikasi, riwayat chat, status sinkron | `lib/data/local/app_database.dart` |
| Pengaturan (kecil, tidak sensitif) | **shared_preferences** | Switch notifikasi, simulasi offline | `lib/data/local/settings_service.dart` |
| Rahasia | **flutter_secure_storage** | Access token dan username | `lib/data/local/secure_storage_service.dart` |

Token **tidak** disimpan di shared_preferences.

### Penerapan di Drift

- **Offline-first**: UI selalu membaca dari database lokal, bukan langsung dari API. Setiap perubahan ditulis ke database lebih dulu, lalu dikirim ke server saat online.
- **Penanda cache**: kolom `lastFetched` (UTC milliseconds) mencatat kapan data terakhir diambil dari server.
- **Penanda sinkronisasi**: kolom `synced` (`false` = ada perubahan lokal yang belum dikirim) dan `updatedAt` (UTC milliseconds).
- **Stream reaktif**: `watchAllWorkouts()` memakai `.watch()`, sehingga UI otomatis diperbarui saat database berubah.
- **Database transaction**: `upsertServerWorkouts()` dan `markSynced()` membungkus penulisan banyak baris dalam satu `transaction` (atomic).
- **Migrasi schema**: `schemaVersion` naik dari 1 ke 2 (status sinkron), 3 (hari/kategori latihan + menu/target/log/profil), lalu 4 (notifikasi + riwayat Tanya Coach) tanpa menghapus data pengguna.
- **CRUD reaktif**: tambah (tombol +), ubah (Tandai Selesai), hapus (geser ke kiri, hanya latihan buatan sendiri).

### Alur data

```
UI (Consumer) <-- WorkoutProvider <-- .watch() stream <-- Drift (sumber kebenaran)
                                                              ^
              tulis lokal dulu (synced = false)               |
                                                              |
              Sinkronkan: kirim yang belum synced --> ApiService (backend Express)
                          lalu tandai synced = true (transaction)
                          lalu ambil data terbaru dari server (transaction)
```

### Kesesuaian dengan materi Pertemuan 9

| Materi (slide) | Implementasi |
|---|---|
| Memilih penyimpanan menurut jenis data (6) | Drift, shared_preferences, flutter_secure_storage |
| shared_preferences untuk pengaturan (8-9, 12) | Notifikasi dan simulasi offline; token tidak di sini |
| flutter_secure_storage, hapus saat logout (10-11) | Token dan username terenkripsi, dihapus saat logout |
| Schema Drift dengan `synced` dan `updated_at` UTC millis (18) | `workout_entries` |
| Query reaktif `.watch()` (19) | `watchAllWorkouts()` |
| Transaksi atomik dan `markSynced` (21-22) | `upsertServerWorkouts()`, `markSynced()` |
| Migrasi schema (23) | `schemaVersion` 1 ke 4 |
| Offline-first (24-26) | Tulis lokal dulu, sinkron lewat tombol Sinkronkan |
| CRUD reaktif (29) | Tambah, ubah, hapus |

### Global State (Provider)

`WorkoutProvider` membaca dari stream Drift. Menekan "Tandai Selesai" di halaman detail langsung terlihat di layar Workout Plan (centang) dan Today's Target ("X / Y latihan"). `AuthProvider` menyimpan status login, `SettingsProvider` menyimpan pengaturan, `InsightProvider` menyimpan feedback/notifikasi, dan `CoachProvider` menyimpan riwayat chat.

## Struktur Folder

```
lib/
├── data/
│   ├── local/          # Drift, shared_preferences, secure storage
│   ├── remote/         # ApiService (REST ke backend Express)
│   └── repositories/   # Penghubung API dan database
├── models/             # Model data
├── providers/          # State management (Provider)
├── screens/            # Tampilan (UI)
└── main.dart
```

## Integrasi Backend

Mobile sekarang memanggil REST API backend melalui `lib/data/remote/api_service.dart`
(header `Authorization: Bearer <token>`). Mobile dan web tidak pernah mengakses
database atau penyedia AI secara langsung.

- Endpoint yang dipakai: login, profil, pilih PT, workout plan, meal plan, target, log harian, notifikasi, dan Tanya Coach.
- Token JWT disimpan di `flutter_secure_storage`; 401 otomatis mengembalikan pengguna ke layar login.
- Cache lokal dibersihkan saat logout / login akun berbeda, supaya data antar-akun tidak tercampur.
- Tombol "+" (latihan buatan pengguna) tetap lokal karena backend belum punya endpoint-nya.
- Langkah kaki diisi manual di form Today's Target (integrasi pedometer belum ada).
- **Insight AI** menampilkan feedback dari rencana yang disetujui PT dan chat **Tanya Coach**. Gemini tetap dipanggil backend; aplikasi tidak menyimpan API key.
- Tanya Coach tidak menggantikan dokter/PT: pertanyaan medis diarahkan ke profesional, jawaban divalidasi backend, dan dibatasi 20 pertanyaan/hari. PT tidak bisa membaca isi chat.
- Saat offline, riwayat chat tetap tampil tetapi tombol kirim dinonaktifkan (jawaban AI harus real-time). Riwayat bisa dihapus dari tab Tanya Coach.

Untuk mendemonstrasikan mode offline, nyalakan **Simulasi offline (demo)** di tab Profil,
lalu tarik layar Workout Plan / Meal Plan ke bawah. Pesan gagal sinkron muncul, tetapi
data tetap tampil dari database lokal.

## Integrasi Native Device & Hardware (Pertemuan 11)

Aplikasi memakai dua fitur perangkat native, lengkap dengan penanganan izin
runtime dan fallback.

### 1. Pedometer (sensor langkah)

- Plugin: `pedometer` 4.2.0, membaca `TYPE_STEP_COUNTER`.
- Izin Android 10+: `ACTIVITY_RECOGNITION` diminta lewat `permission_handler`.
- Baseline harian disimpan di `shared_preferences`; langkah dihitung dari selisih
  pembacaan sensor sejak boot (`lib/utils/pedometer_math.dart`).
- Langkah otomatis mengisi **Today's Target** dan tersimpan ke Drift lalu disinkronkan
  ke backend.
- Fallback:
  - izin ditolak → pesan + tombol **Pengaturan**, input manual tetap bisa dipakai;
  - sensor tidak tersedia (sebagian Samsung) → pesan + input manual;
  - offline → langkah tetap tersimpan lokal, sinkron saat online.

### 2. Kunci biometrik

- Plugin: `local_auth` 3.0.3.
- Izin Android: `USE_BIOMETRIC` (+ `USE_FINGERPRINT` untuk perangkat lama).
- `MainActivity` memakai `FlutterFragmentActivity` (wajib untuk `local_auth`).
- Aktifkan di **Profil > Kunci biometrik**; verifikasi dulu sebelum diaktifkan.
- Saat app dibuka kembali, layar **Aplikasi Terkunci** muncul; ketuk **Buka** lalu
  verifikasi dengan sidik jari/PIN.
- Fallback ke PIN/pola perangkat (`biometricOnly: false`). Bila verifikasi gagal,
  layar kunci menyediakan tombol **Buka** (coba lagi) dan **Keluar**.

### Izin di AndroidManifest

```xml
<uses-permission android:name="android.permission.ACTIVITY_RECOGNITION"/>
<uses-permission android:name="android.permission.USE_BIOMETRIC"/>
<uses-permission android:name="android.permission.USE_FINGERPRINT"/>
```

### Demo di HP fisik

Pedometer **tidak bisa didemokan di emulator** karena emulator tidak punya sensor
step counter. Gunakan HP Android fisik.

1. Aktifkan **Developer options + USB debugging**.
2. Hubungkan USB, lalu `adb devices` dan izinkan di HP.
3. Backend di laptop, pilih salah satu:
   - **USB:** `adb reverse tcp:3000 tcp:3000`, lalu di app
     **Profil > Alamat Server** isi `http://127.0.0.1:3000/api`.
   - **Hotspot HP / Wi-Fi:** isi `http://<IP-LAN-laptop>:3000/api` dan izinkan
     port 3000 di firewall.
4. Jalankan `flutter run`, atau install APK:
   `adb install -r build\app\outputs\flutter-apk\app-debug.apk`.
5. Di **Today's Target**, tekan **Aktifkan** pada kartu Pedometer, izinkan
   aktivitas fisik, lalu berjalan beberapa langkah.
6. Di **Profil**, aktifkan **Kunci biometrik** dan uji dengan menutup/membuka app.

> Catatan: `permission_handler` dipin ke `^12.0.0` karena versi 13.x membutuhkan
> compileSdk 37, sedangkan proyek ini memakai compileSdk 36.

## Tampilan Aplikasi (Hasil Slicing)

| Login | Today's Target | Workout Plan |
|---|---|---|
| ![Login](screenshots/01_login.png) | ![Target](screenshots/02_target.png) | ![Workout Plan](screenshots/03_workout_plan.png) |

| Detail Latihan | Mode Offline | Profil |
|---|---|---|
| ![Detail](screenshots/04_detail_push_up.png) | ![Offline](screenshots/05_workout_plan_offline.png) | ![Profil](screenshots/06_profil.png) |

### Sinkronisasi dan CRUD

| Tambah latihan (belum tersinkron) | Setelah Sinkronkan | Offline dengan perubahan tertunda |
|---|---|---|
| ![Tambah](screenshots/07_tambah_belum_sinkron.png) | ![Sinkron](screenshots/08_setelah_sinkron.png) | ![Tertunda](screenshots/09_offline_perubahan_tertunda.png) |
