'use strict';

// Alat admin (terminal) untuk mereset password user tanpa layanan email.
// Pengguna yang lupa password menghubungi admin/PT; admin lalu menjalankan ini.
//
// Pakai:
//   npm run reset:password -- <username|email> [password-baru]
//   node scripts/reset-password.js klien_demo demo12345
//   node scripts/reset-password.js klien_demo      (password acak ditampilkan)
//
// Koneksi mengikuti .env (DB_HOST/DB_PORT/DB_USER/DB_PASSWORD/DB_NAME/DB_SSL).
// Untuk TiDB: set env seperti saat seed-demo (DB_SSL=true, DB_PORT=4000, dst.).

require('dotenv').config();
const crypto = require('crypto');
const bcrypt = require('bcryptjs');
const pool = require('../src/config/db');

function randomPassword(length = 10) {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
  let out = '';
  for (let i = 0; i < length; i += 1) {
    out += chars[crypto.randomInt(chars.length)];
  }
  return out;
}

async function main() {
  const [identifier, passwordArg] = process.argv.slice(2);

  if (!identifier) {
    console.error('Pakai: node scripts/reset-password.js <username|email> [password-baru]');
    process.exitCode = 1;
    return;
  }
  if (passwordArg !== undefined && passwordArg.length < 6) {
    console.error('Password minimal 6 karakter.');
    process.exitCode = 1;
    return;
  }

  const newPassword = passwordArg === undefined ? randomPassword() : passwordArg;
  const ident = identifier.trim();

  const [rows] = await pool.query(
    `SELECT user_id, username, role FROM users WHERE username = ? OR email = ? LIMIT 1`,
    [ident, ident]
  );
  if (rows.length === 0) {
    console.error(`User "${ident}" tidak ditemukan.`);
    process.exitCode = 1;
    return;
  }

  const user = rows[0];
  const passwordHash = await bcrypt.hash(newPassword, 10);
  await pool.query(
    `UPDATE users SET password_hash = ? WHERE user_id = ?`,
    [passwordHash, user.user_id]
  );

  console.log(`Password untuk ${user.username} (${user.role}) berhasil direset.`);
  if (passwordArg === undefined) {
    console.log(`Password sementara: ${newPassword}`);
    console.log('Berikan ke pemilik akun; minta segera menggantinya.');
  }
}

main()
  .catch((e) => {
    console.error('Gagal reset password:', e.message);
    process.exitCode = 1;
  })
  .finally(async () => {
    try {
      await pool.end();
    } catch (e) {
      // abaikan error saat menutup pool
    }
  });
