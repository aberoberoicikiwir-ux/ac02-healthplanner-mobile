# Deploy Gratis & Permanen — HEALTHMAXXING

Panduan menaruh aplikasi di internet **gratis** (tanpa laptop menyala) memakai:

| Bagian | Layanan | Peran |
|---|---|---|
| Frontend | **Vercel** | Next.js (dashboard PT) + domain `healthmaxxing.web.id` |
| Backend | **Render** (free) | Express API |
| Database | **TiDB Cloud Serverless** (free) | MySQL-compatible, 5 GB |

> Domain: **healthmaxxing.web.id** (NS bawaan `ns1.indo.domains` / `ns2.indo.domains`, DNS dikelola di panel indo.domains).

Hasil akhir:
- Web: `https://healthmaxxing.web.id` (akun PT `pt_demo` / `demo12345`)
- API: `https://<nama-service>.onrender.com/api` (opsional `https://api.healthmaxxing.web.id/api`)

> Catatan free tier: service Render **tidur** setelah ±15 menit tanpa akses. Request pertama setelah tidur bisa lambat (±30–60 detik), lalu normal. Bisa dicegah dengan UptimeRobot/cron-job mem-ping `/api/health` tiap 10 menit (opsional).

---

## 0. Yang perlu disiapkan

- Akun **GitHub** (repo sudah ada).
- Daftar akun gratis: **Vercel**, **Render**, **TiDB Cloud**.
- Repo sudah ter-push ke GitHub.
- MySQL client lokal (sudah ada): `D:\mysql8\PFiles64\MySQL\MySQL Server 8.4\bin\mysql.exe`.
- Password yang **akan dipakai** (jangan di-commit):
  - `JWT_SECRET` — string acak panjang (≥32 karakter).
  - `INTERNAL_API_KEY` — string acak (≥16 karakter).
  - `GEMINI_API_KEY`, `GEMINI_MODEL` — dari `.env` lokal / Google AI Studio.

Contoh membuat string acak di PowerShell:
```powershell
-join ((48..57) + (65..90) + (97..122) | Get-Random -Count 40 | ForEach-Object {[char]$_})
```

---

## 1. Siapkan Database (TiDB Cloud Serverless)

1. Daftar/masuk ke <https://tidbcloud.com>.
2. **Create Cluster** → pilih **Serverless** → region terdekat (mis. Singapore `ap-southeast-1`) → Create.
3. Tunggu cluster aktif, buka **Connect**:
   - Catat **Host** (mis. `gateway01.ap-southeast-1.prod.aws.tidbcloud.com`), **Port** (`4000`), **User** (mis. `xxxx.root`), **Password** (generate/salin).
   - Unduh **CA certificate** (mis. `ca.pem` / `isrg-root-x1.pem`) → simpan, mis. `D:\tidb-ca.pem`.
4. Impor schema + seed dari laptop (jalankan di folder `backend`):

```powershell
$MYSQL = "D:\mysql8\PFiles64\MySQL\MySQL Server 8.4\bin\mysql.exe"
$HOST  = "<host-tidb>"
$USER  = "<user-tidb>"

# 1) Struktur tabel + database healthmaxxing (file diawali CREATE DATABASE ... USE healthmaxxing;)
& $MYSQL -h $HOST -P 4000 -u $USER -p --ssl-mode=REQUIRED --default-character-set=utf8mb4 -e "source healthmaxxing_schema.sql"

# 2) Data master (latihan & makanan)
& $MYSQL -h $HOST -P 4000 -u $USER -p --ssl-mode=REQUIRED --default-character-set=utf8mb4 -e "source healthmaxxing_seed.sql"

# 3) Cek tabel
& $MYSQL -h $HOST -P 4000 -u $USER -p --ssl-mode=REQUIRED -e "USE healthmaxxing; SHOW TABLES;"
```

> Karena `-p` tanpa nilai, MySQL akan meminta password. `source` membaca file lewat client, jadi tidak ada masalah redirect `<` di PowerShell.
> Jika `CREATE DATABASE` ditolak, buat database `healthmaxxing` dulu lewat SQL Editor di console TiDB, lalu jalankan ulang.

5. Buat akun demo & data contoh **dari laptop** (skrip menolak jalan saat `NODE_ENV=production`, jadi ini dilakukan sebelum/saat lokal, dengan koneksi diarahkan ke TiDB):

```powershell
cd C:\Users\ASUS\ac02-healthplanner-mobile\backend

$env:NODE_ENV      = "development"
$env:DB_HOST       = "$HOST"
$env:DB_PORT       = "4000"
$env:DB_USER       = "$USER"
$env:DB_PASSWORD   = "<password-tidb>"
$env:DB_NAME       = "healthmaxxing"
$env:DB_SSL        = "true"
$env:DB_SSL_CA     = "D:\tidb-ca.pem"   # opsional; kosongkan jika verifikasi CA sistem sudah jalan
$env:AI_PROVIDER   = "mock"             # hemat kuota Gemini saat seeding

node scripts/seed-demo.js

# Bersihkan variabel env setelah selesai (agar kembali memakai .env lokal)
Remove-Item Env:DB_HOST,Env:DB_PORT,Env:DB_USER,Env:DB_PASSWORD,Env:DB_NAME,Env:DB_SSL,Env:DB_SSL_CA,Env:NODE_ENV,Env:AI_PROVIDER -ErrorAction SilentlyContinue
```

Hasil: akun `klien_demo` dan `pt_demo` (password `demo12345`) + data demo ada di TiDB.

> Alternatif: impor `database.sql` (salinan schema, tanpa data) kalau hanya butuh struktur; tapi panduan ini memakai `healthmaxxing_schema.sql` + `healthmaxxing_seed.sql`.

---

## 2. Deploy Backend ke Render

1. Masuk <https://render.com> → **New** → **Blueprint** → pilih repo GitHub ini.
   - Atau **New → Web Service** manual dengan: Root Directory `backend`, Build `npm install`, Start `npm start`, Plan **Free**, Health Check `/api/health`.
2. Render membaca `render.yaml`. Isi variabel yang diminta (`sync: false`):
   - `DB_HOST` = host TiDB
   - `DB_USER` = user TiDB
   - `DB_PASSWORD` = password TiDB
   - `JWT_SECRET` = string acak ≥32
   - `INTERNAL_API_KEY` = string acak ≥16
   - `GEMINI_API_KEY` = API key Gemini
   - `GEMINI_MODEL` = nama model Gemini
3. Jika perlu menambah `DB_SSL_CA`, buka **Environment** service lalu tambahkan manual (isinya path TIDAK berguna di Render; isi **PEM** CA, atau kosongkan dan andalkan `DB_SSL=true`). Bila verifikasi CA bermasalah, set `DB_SSL=no-verify` sementara.
4. Deploy. Setelah selesai, buka:
   `https://<nama-service>.onrender.com/api/health`
   Harus membalas: `{"status":"ok","message":"HealthMaxxing API is running."}`
5. (Opsional) Custom domain: **Settings → Custom Domains** → tambah `api.healthmaxxing.web.id`, lalu buat CNAME `api` → `<nama-service>.onrender.com` di DNS indo.domains.

> Render otomatis memberi `PORT`; biarkan. `NODE_ENV=production` sudah diset di `render.yaml` (itu sebabnya `seed:demo` tidak dijalankan di Render).

---

## 3. Deploy Frontend ke Vercel

1. Masuk <https://vercel.com> → **Add New → Project** → import repo GitHub ini.
2. Atur:
   - **Root Directory**: `frontend`
   - **Framework Preset**: Next.js (otomatis)
   - **Environment Variables**: `API_URL` = `https://<nama-service>.onrender.com/api`
3. **Deploy**. Buka `https://<project>.vercel.app`, coba login `pt_demo` / `demo12345`.
4. Pasang domain:
   - **Project → Settings → Domains → Add** → `healthmaxxing.web.id` (dan `www.healthmaxxing.web.id`).
   - Vercel menampilkan record DNS yang harus dibuat. Karena domain memakai NS `ns1/ns2.indo.domains`, tambahkan record di panel **DNS** indo.domains (ikuti nilai persis dari Vercel; umumnya):
     - `A` — Name `@` — Value `76.76.21.21`
     - `CNAME` — Name `www` — Value `cname.vercel-dns.com`
   - Tunggu status **Valid** + SSL aktif. Buka `https://healthmaxxing.web.id`.

> Setiap mengubah Environment Variable di Vercel, lakukan **Redeploy** agar dipakai.

---

## 4. HP/APK ke Backend Publik

- Build APK terbaru sudah memakai default `https://healthmaxxing-api.onrender.com/api`.
- Bisa juga diubah di aplikasi: **Profil → Alamat Server** (mis. ke `https://api.healthmaxxing.web.id/api` bila custom domain dipasang).
- Untuk pengembangan lokal, arahkan kembali ke `http://10.0.2.2:3000/api` (emulator) atau `http://<IP-LAN-laptop>:3000/api` (HP fisik).

---

## 5. Setelah Live

- Update **Bab III "Website Production"** di buku petunjuk (`laporan/generate_manual.py`) dari *Belum dideploy* menjadi `https://healthmaxxing.web.id`, lalu regenerate DOCX/PDF.
- Uji cepat: login web, buka daftar klien, detail klien, review rencana, Tanya Coach di mobile.
- **Jangan commit `.env`**. Simpan secret hanya di dashboard Vercel/Render.

---

## Troubleshooting

| Gejala | Penyebab / solusi |
|---|---|
| Backend gagal start: `ECONNREFUSED` / timeout DB | Cek `DB_HOST`, `DB_PORT=4000`, `DB_USER`, `DB_PASSWORD`, `DB_SSL=true`. |
| Error sertifikat TLS | Isi `DB_SSL_CA` dengan isi file `ca.pem` (PEM), atau sementara `DB_SSL=no-verify`. |
| Web login gagal, API error 500 | Cek `API_URL` di Vercel sudah `https://...onrender.com/api` dan sudah redeploy. |
| Request pertama lambat | Free tier Render tidur; tunggu ±30–60 dtk. Pakai UptimeRobot untuk keep-alive. |
| `seed:demo` menolak jalan | Skrip menolak saat `NODE_ENV=production`; jalankan dari laptop dengan `NODE_ENV=development` (langkah 1.5). |
| AI tidak jalan | Pastikan `AI_PROVIDER=gemini`, `GEMINI_API_KEY`, `GEMINI_MODEL` benar di Render, lalu redeploy. |
