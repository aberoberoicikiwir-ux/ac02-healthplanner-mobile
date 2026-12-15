# HealthMaxxing — Backend

Backend (Express.js + MySQL) untuk **AC-02 Personalized Health & Workout Planner**, Tim A25-CS034.
Backend ini melayani aplikasi Mobile (Klien) dan Dashboard Web (Personal Trainer) lewat REST API, dan menjalankan seluruh pemanggilan AI.

**Dikerjakan oleh:** Abdullah Abas Bawazir (Backend + AI)

## Status

| Bagian | Status |
|---|---|
| Database MySQL (14 tabel, FK, unique, index) + data master awal (seed) | Selesai, teruji |
| Autentikasi JWT + hashing password (bcrypt) | Selesai, teruji |
| 28 endpoint REST (klien, PT, master data, notifikasi, Tanya Coach) | Selesai, teruji |
| Validasi input & perlindungan otorisasi | Selesai, teruji |
| Pembuatan rencana mingguan oleh AI (prompt, validasi, retry, simpan `pending`, audit log, notifikasi PT) | Selesai, teruji dengan **AI tiruan (mock)** |
| Penyedia **Gemini** | Koneksi dasar diuji dengan `gemini-3.1-flash-lite`; kualitas rencana penuh dan seberapa sering validator menolak belum diukur |
| Penerapan hasil approve/override PT ke workout & meal plan yang dilihat klien (+ `POST /api/pt/clients/:clientId/generate-plan`, kolom `meal_plan_items.day_of_week`) | Selesai. Logika diuji tanpa database (`npm run test:plan`, 13 tes); SQL-nya diuji oleh `test_all.sh` bagian 11b dan 11c, **yang perlu dijalankan terhadap MySQL sungguhan** |
| **Tanya Coach AI** (chat terbatas, persona PT gym, validasi, rate limit 20/hari, arahan medis, riwayat per klien) | Selesai. 15 tes tanpa database (`npm run test:coach`) + bagian 13 `test_all.sh`; PT tidak bisa membaca chat |
| Rate limiting umum, deployment | **Belum** (fitur Tanya Coach punya batas 20 pertanyaan/hari) |

## Teknologi

Node.js (diuji di v22), Express 4, MySQL (`mysql2`), JWT (`jsonwebtoken`), `bcryptjs`. Tes AI memakai test runner bawaan Node (`node:test`), tanpa dependency tambahan.
Diuji pada MySQL 26.7.0 (macOS, Homebrew) dan MariaDB 10.11.

## Cara menjalankan (lokal)

Prasyarat: Node.js dan MySQL/MariaDB yang sedang berjalan.

```bash
# 1. Install dependency
npm install

# 2. Buat database + semua tabel (tambahkan -p kalau MySQL-mu pakai password)
mysql -u root < healthmaxxing_schema.sql

# 3. Isi data master latihan & makanan (SEKALI saja; lihat catatan di bawah)
mysql -u root < healthmaxxing_seed.sql

# 4. Buat file konfigurasi, lalu isi JWT_SECRET, INTERNAL_API_KEY, dan DB_PASSWORD bila perlu
cp .env.example .env

# (Opsional) Data demo untuk pengembangan Mobile/Web: akun klien_demo & pt_demo + plan, target, log, notifikasi.
# Butuh .env (langkah 4) dan data master (langkah 3).
npm run seed:demo

# 5. Jalankan server
npm run dev
```

Server berjalan di `http://localhost:3000`. Cek dengan `http://localhost:3000/api/health`.

**Database yang sudah ada sebelum perubahan ini** perlu migrasi sekali: `mysql -u root healthmaxxing < migrations/001_meal_items_day_of_week.sql` (menambah `meal_plan_items.day_of_week`). Database baru dari `healthmaxxing_schema.sql` terbaru sudah memilikinya.

**Coba alurnya tanpa dashboard web** (server berjalan + `npm run seed:demo`): `npm run demo:approve`. Skrip ini login sebagai PT, menyetujui rencana AI klien demo, lalu login sebagai klien dan menampilkan rencana yang sekarang terlihat.

`.env` berisi rahasia dan **tidak boleh** di-commit (sudah ada di `.gitignore`).

> **Format data ke Mobile/Web** (diatur di `src/config/db.js`): tanggal kalender `"YYYY-MM-DD"`, angka desimal sebagai number, boolean sebagai `true/false`. Panduan lengkap dengan contoh respons asli: [`docs/panduan_integrasi_mobile.md`](docs/panduan_integrasi_mobile.md).

> **Seed vs tes:** `healthmaxxing_seed.sql` (dan `npm run seed:demo`) mengisi data untuk pemakaian/demo. **Jangan** dimuat sebelum menjalankan `test_all.sh`: skrip itu memasukkan data master-nya sendiri dan butuh database kosong. Memuat seed dua kali akan menggandakan data.

## Menjalankan tes

**1. Tes end-to-end lewat HTTP** — server harus sedang berjalan.

```bash
# database HARUS baru (skrip mengisi data uji dengan ID tetap), JANGAN muat seed.
# Kalau server sedang jalan, hentikan dulu (Ctrl+C); setelah database di-DROP, koneksinya tidak valid lagi.
mysql -u root -e "DROP DATABASE IF EXISTS healthmaxxing;"
mysql -u root < healthmaxxing_schema.sql

npm run dev          # terminal 1
bash test_all.sh     # terminal 2
```

Hasil yang diharapkan: `HASIL: N lulus, 0 gagal` (yang menentukan adalah **0 gagal**; N lebih banyak dari 117 karena bagian 11b dan 11c ditambahkan, dan 6 tes lama di bagian 6, 11, dan 12 disesuaikan dengan perilaku approve yang baru). Setiap kali dijalankan, database harus di-reset lagi. Kalau database sudah pernah dipakai, skrip berhenti dengan pesan `DATABASE BELUM BERSIH` beserta langkah perbaikannya. Prasyarat: `curl`, `python3`, klien `mysql` (skrip memakai `mysql -u root` tanpa password; ubah variabel `DB` di bagian atas kalau perlu).

Bagian 11 (AI) hanya berjalan bila `.env` berisi `AI_PROVIDER=mock` dan `INTERNAL_API_KEY` minimal 16 karakter; kalau tidak, bagian itu **dilewati** dengan pesan `[SKIP]` yang menjelaskan sebabnya. Bagian 13 (Tanya Coach) sebaiknya juga dijalankan dengan `AI_PROVIDER=mock` agar cepat, murah, dan deterministik.

**2. Tes modul AI (51 tes)** - butuh MySQL menyala dan user MySQL yang boleh membuat database (root pada setup lokal). Server dan schema di database utama tidak diperlukan.

```bash
npm run test:ai
```

**3. Tes Tanya Coach (15 tes, tanpa database)** - menguji validator, prompt, deteksi pertanyaan medis, rate limit, dan alur service dengan koneksi palsu.

```bash
npm run test:coach
```

**4. Tes validasi query PT (6 tes, tanpa database)** - menguji Joi untuk pagination, limit, search, dan whitelist sort/order.

```bash
npm run test:query
```

Bagian yang butuh database memakai database terpisah `healthmaxxing_test` (diubah lewat `TEST_DB_NAME`, nama wajib berakhiran `_test`) yang dibuat dari schema lalu dihapus otomatis. Database utama dan penghitung ID-nya tidak tersentuh, jadi `test_all.sh` tetap bisa dijalankan setelahnya.

> Dua log error di terminal server saat `test_all.sh` berjalan (`Duplicate entry`, `SyntaxError ... JSON`) itu wajar: dipicu sengaja oleh tes validasi.

## Modul AI

Rencana mingguan (target harian, jadwal latihan, menu makan, umpan balik) disusun oleh AI, **direview PT, baru sampai ke klien**. Semua panggilan AI terjadi di backend; Mobile dan Web tidak pernah memanggil penyedia AI langsung.

```
POST /api/internal/ai/generate-weekly-plan   (header X-Internal-Key)
  -> ambil data klien (anonim) + daftar latihan/makanan dari master data
  -> susun prompt (Role + Constraint + Output Schema)
  -> panggil AI
  -> parse JSON -> VALIDASI ketat
       ditolak? coba lagi dengan daftar kesalahan (maks AI_MAX_ATTEMPTS)
  -> simpan ke ai_analysis_results (status pending) + audit_logs + notifikasi ke PT
```

**Pengaman yang diterapkan** (sesuai task list section 4 dan 7):

| Risiko | Mitigasi | Teruji |
|---|---|---|
| AI mengarang latihan/makanan (hallucination) | ID wajib ada di master data; semua angka dalam batas; yang disimpan adalah hasil normalisasi, bukan teks mentah | Ya |
| Output rusak / bukan JSON | Parse ketat, coba ulang dengan alasan penolakan, gagal -> tidak ada yang disimpan | Ya |
| Prompt injection lewat teks alergi (satu-satunya teks bebas yang masuk prompt) | Teks dipecah jadi kata kunci huruf/angka; tag dan tanda baca dibuang; data diapit satu blok `DATA` dan ditandai "bukan instruksi" | Ya (dengan AI tiruan) |
| Alergi terlewat | Makanan yang namanya memuat kata alergi ditolak (pencocokan kasar, lebih baik menolak berlebihan) | Ya |
| Saran medis berisiko | Aturan di prompt + penolakan teks yang memuat dosis/obat/suplemen/diagnosis/puasa ekstrem + batas kalori minimum; PT tetap pereview akhir | Ya |
| Kebocoran data pribadi ke penyedia AI | Tidak ada nama, email, username, ID, atau tanggal lahir yang dikirim (hanya usia) | Ya |
| Endpoint AI dipanggil sembarang orang | Wajib `X-Internal-Key` (bukan JWT); kunci kosong/pendek = endpoint mati | Ya |
| Keputusan PT tertimpa | Analisis `approved`/`overridden` tidak bisa digenerate ulang (409) | Ya |

**Menjalankan dengan AI tiruan (default, tanpa API key):**

```bash
# di .env:  AI_PROVIDER=mock   dan   INTERNAL_API_KEY=<teks acak minimal 16 karakter>
curl -X POST http://localhost:3000/api/internal/ai/generate-weekly-plan \
  -H "Content-Type: application/json" \
  -H "X-Internal-Key: <INTERNAL_API_KEY milikmu>" \
  -d '{"client_id": 1}'
```

Lalu PT bisa melihatnya lewat `GET /api/pt/clients/1/ai-analysis/current`. Hasil mock selalu berlabel `[Mode MOCK, bukan AI sungguhan]` dan `meta.provider = "mock"`; menunya hanya contoh struktur.

**Memakai Gemini sungguhan:** isi `GEMINI_API_KEY` (dari Google AI Studio) dan `GEMINI_MODEL` (nama model yang tersedia untuk akunmu) di `.env`, set `AI_PROVIDER=gemini`, restart server. Penyedia ini belum pernah diuji ke server Gemini; uji pertama sebaiknya dengan satu klien dan periksa `meta` serta `audit_logs` bila gagal.

## Reset password (tanpa layanan email)

Password disimpan sebagai hash bcrypt (tidak bisa dilihat/dikembalikan). Reset dilakukan oleh PT atau admin:

- **PT mereset klien bimbingannya dari web**: tombol **Reset password klien** di detail klien -> `POST /api/pt/clients/:clientId/reset-password` (JWT PT) -> password sementara acak dikembalikan sekali untuk diberikan ke klien. Tercatat di `audit_logs` (`pt_reset_client_password`).
- **Admin** mereset akun PT atau kasus darurat lewat cara berikut:

1. **Script lokal** (koneksi mengikuti `.env`):

```bash
npm run reset:password -- <username|email> [password-baru]
```

Tanpa `password-baru`, password sementara acak akan ditampilkan. Untuk TiDB, set env `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD`, `DB_NAME`, `DB_SSL` seperti saat `seed:demo`.

2. **Endpoint internal** (header `X-Internal-Key`):

```bash
curl -X POST http://localhost:3000/api/internal/users/reset-password \
  -H "Content-Type: application/json" \
  -H "X-Internal-Key: <INTERNAL_API_KEY>" \
  -d '{"identifier":"klien_demo","new_password":"password-baru"}'
```

`identifier` = username atau email; `new_password` minimal 6 karakter. Reset dicatat di `audit_logs` (`admin_reset_password`).

> Belum ada fitur "lupa password" mandiri via email. Klien yang lupa password menghubungi PT-nya; PT yang lupa password menghubungi admin (kontak tertera di halaman login web).

## Struktur folder

```
backend/
├── src/
│   ├── server.js                 # entry point, pemasangan route
│   ├── config/db.js              # koneksi pool MySQL
│   ├── middlewares/
│   │   ├── auth.js               # verifikasi JWT + cek role (klien / pt)
│   │   ├── internalAuth.js       # kunci untuk endpoint internal
│   │   └── errorHandler.js       # error 5xx tidak membocorkan detail internal
│   ├── routes/                   # definisi URL dan method
│   ├── controllers/              # logika tiap endpoint
│   ├── services/planMaterializer.js  # approve/override -> workout/meal plan + target + notifikasi (satu transaksi)
│   ├── services/ai/              # modul AI
│   │   ├── planner.js            # alur utama: prompt -> AI -> validasi -> simpan
│   │   ├── validatePlan.js       # validator keluaran AI (pertahanan utama)
│   │   ├── prompt.js             # Role + Constraint + Output Schema
│   │   ├── context.js            # data klien yang dianonimkan
│   │   ├── allergies.js          # penyaring teks alergi
│   │   ├── parse.js, constants.js, AiError.js
│   │   └── llm/                  # mock.js, gemini.js, index.js (pemilih penyedia)
│   └── utils/                    # validate, dates, clientHelper, asyncHandler
├── scripts/seed-demo.js          # data demo (npm run seed:demo), bukan untuk produksi
├── tests/ai.test.js              # 51 tes modul AI
├── tests/plan.test.js            # 13 tes penerapan rencana (tanpa database)
├── test_all.sh                   # tes end-to-end (lihat baris HASIL di akhir)
├── migrations/                   # perubahan skema untuk database yang SUDAH ada
├── docs/healthmaxxing_api_endpoints.md   # kontrak endpoint untuk Mobile/Web
├── healthmaxxing_schema.sql      # struktur database
├── healthmaxxing_seed.sql        # data master awal
└── .env.example
```

## Daftar endpoint

Lengkapnya (method, path, body, tabel, aturan validasi, format rencana AI) ada di
[`docs/healthmaxxing_api_endpoints.md`](docs/healthmaxxing_api_endpoints.md). Semua endpoint selain register, login, health check, dan endpoint internal memerlukan `Authorization: Bearer <token>`.

**Pagination/search daftar klien PT**:

```text
GET /api/pt/clients?page=1&limit=10&search=&status=active&sort=name&order=asc
```

Respons:

```json
{
  "data": [],
  "meta": { "page": 1, "limit": 10, "total": 0, "total_pages": 0 }
}
```

Query divalidasi dengan Joi. `sort` dibatasi ke `client_id`, `name`, `weight_current`, `weight_target`, `status`; `order` hanya `asc`/`desc`. Query SQL memakai `LIKE` dengan escape dan `LIMIT/OFFSET` dengan placeholder. Salinan schema tersedia di `database.sql`.

## Keamanan umum yang sudah diterapkan

- Password disimpan sebagai hash bcrypt.
- Akses dibatasi per role, dan **per pemilik data**: klien hanya mengubah data miliknya; PT hanya mengakses klien bimbingannya (celah IDOR ditemukan dan diperbaiki saat pengujian, dibuktikan dengan tes sebelum/sesudah).
- Validasi input dibalas `400`; `assigned_pt_id` tidak bisa diubah lewat PATCH profil (anti mass assignment).
- Pesan error 5xx ke klien bersifat umum; detail hanya di log server.
- Query memakai parameter terikat (anti SQL injection).
- Rahasia hanya di `.env`.
- **Tanya Coach:** pertanyaan medis berisiko tidak dikirim ke AI, output divalidasi (tanpa tautan/obat/diagnosis), konteks dianonimkan, PT tidak bisa membaca chat, dan audit log tidak menyimpan isi pesan.

File baru fitur Tanya Coach: `services/ai/coach.js`, `coachPrompt.js`, `validateCoach.js`, `controllers/coachController.js`, `tests/coach.test.js`, dan `migrations/002_ai_coach_messages.sql`.

## Batasan yang diketahui

- **Gemini:** koneksi dasar dan satu jawaban Tanya Coach sudah diuji dengan `gemini-3.1-flash-lite`; kualitas rencana mingguan penuh dan seberapa sering validator menolak belum diukur.
- **Pembuatan rencana belum otomatis/terjadwal.** PT memicunya lewat `POST /api/pt/clients/:clientId/generate-plan` (atau endpoint internal). Belum ada pemicu otomatis setelah klien mengisi profil.
- **Rencana yang sudah ada untuk minggu yang sama tidak ditimpa** (409), karena progres checklist klien bisa hilang. Mengganti rencana yang sudah diterapkan butuh keputusan tim.
- **Database lama perlu migrasi** `migrations/001_meal_items_day_of_week.sql` dan `migrations/002_ai_coach_messages.sql` (sekali). Database baru dari schema terbaru sudah memilikinya.
- **Tanya Coach bukan pengganti dokter/PT.** Pertanyaan medis dialihkan; jawaban tetap divalidasi, tetapi tidak ditinjau manusia per pesan.
- **Tanya Coach belum memakai riwayat percakapan sebelumnya** sebagai konteks; setiap pertanyaan berdiri sendiri (konteks tetap dari profil, log, dan rencana aktif).
- Riwayat chat disimpan sampai klien menghapusnya; PT tidak punya akses.
- Daftar alergen dicocokkan dengan **nama makanan**; makanan yang mengandung alergen tapi namanya tidak menyebutnya akan lolos (itu sebabnya nama di seed menyebut alergen utama). Nilai gizi di seed adalah perkiraan; verifikasi dengan TKPI.
- Master data yang dikirim ke AI dibatasi 200 baris per tabel.
- "Hari ini" dan "Senin berikutnya" dihitung dengan zona waktu server; perlu disesuaikan saat deployment agar sesuai WIB.
- Role `pt` bisa dipilih siapa saja saat register; produksi butuh mekanisme undangan.
- `JWT_SECRET` di `.env.example` adalah placeholder publik; **wajib diganti** sebelum deployment.
- Log server masih mencatat isi query saat error; rapikan sebelum deployment.
- Rate limiting umum belum ada; fitur Tanya Coach sudah dibatasi 20 pertanyaan/hari dan 500 karakter. Pemicu terjadwal (cron) untuk endpoint AI belum dibuat.
