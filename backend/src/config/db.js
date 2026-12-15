const mysql = require('mysql2/promise');
const fs = require('fs');
require('dotenv').config();

// Koneksi TLS opsional untuk MySQL cloud (mis. TiDB Cloud Serverless / Aiven):
//   DB_SSL kosong/false -> tanpa TLS (MySQL lokal)
//   DB_SSL=true         -> TLS + verifikasi sertifikat (pakai CA sistem)
//   DB_SSL=no-verify    -> TLS tanpa verifikasi (darurat saja)
//   DB_SSL_CA           -> path file CA atau isi PEM dari provider
function buildSslConfig() {
  const raw = String(process.env.DB_SSL || '').trim().toLowerCase();
  if (!raw || ['false', '0', 'off', 'no'].includes(raw)) return undefined;

  const ssl = {
    rejectUnauthorized: !['no-verify', 'skip-verify', 'insecure'].includes(raw),
    minVersion: 'TLSv1.2',
  };
  const ca = process.env.DB_SSL_CA;
  if (ca) {
    ssl.ca = ca.includes('BEGIN CERTIFICATE') ? ca : fs.readFileSync(ca, 'utf8');
  }
  return ssl;
}

const ssl = buildSslConfig();

// Connection pool — dipakai bareng di semua controller, jadi nggak
// bikin koneksi baru tiap ada request (lebih efisien).
//
// Format data yang dikirim ke Mobile/Web (diatur di sini supaya konsisten di semua endpoint):
//  - kolom DATE      -> string "YYYY-MM-DD". Tanpa ini, mysql2 membuat objek Date yang saat
//                       di-JSON jadi "1999-03-01T17:00:00.000Z" (bergeser sehari di WIB).
//  - kolom DECIMAL   -> angka (number), bukan teks "160.50".
//  - kolom BOOLEAN   -> true/false, bukan 1/0 (sama dengan format yang diterima PATCH).
// Kolom DATETIME (created_at, dst.) tetap berupa timestamp ISO UTC, mis. "2026-11-05T18:45:42.000Z".
const pool = mysql.createPool({
  host: process.env.DB_HOST,
  port: Number(process.env.DB_PORT) || 3306,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  database: process.env.DB_NAME,
  // DATETIME (mis. reviewed_at, created_at) di TiDB Cloud tersimpan dalam UTC.
  // 'Z' = baca/tulis DATETIME sebagai UTC. Untuk MySQL lokal yang menyimpan WIB,
  // set DB_TIMEZONE=local (atau +07:00) di .env.
  timezone: process.env.DB_TIMEZONE || 'Z',
  ...(ssl ? { ssl } : {}),
  waitForConnections: true,
  connectionLimit: 10,
  queueLimit: 0,
  dateStrings: ['DATE'],
  decimalNumbers: true,
  typeCast(field, next) {
    if (field.type === 'TINY' && field.length === 1) {
      const v = field.string();
      return v === null ? null : v === '1';
    }
    return next();
  },
});

module.exports = pool;
