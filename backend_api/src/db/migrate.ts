import fs from 'node:fs/promises';
import path from 'node:path';
import bcrypt from 'bcryptjs';
import { pool } from './pool';

export async function runMigrationsAndSeed(): Promise<void> {
  const sqlPath = path.resolve(process.cwd(), 'migrations/001_init.sql');
  const sql = await fs.readFile(sqlPath, 'utf8');
  await pool.query(sql);

  // Seed 2 default accounts:
  // 1) Web Admin: admin / Admin@123!
  // 2) Mobile Technician (matching mock_server default): kythuat01@company.vn / MatKhauBaoMat123!
  const adminHash = await bcrypt.hash('Admin@123!', 10);
  const techHash = await bcrypt.hash('MatKhauBaoMat123!', 10);

  await pool.query(
    `INSERT INTO users (id, username, email, password_hash, full_name, role, is_active)
     VALUES ($1, $2, $3, $4, $5, 'admin', TRUE)
     ON CONFLICT (id) DO NOTHING`,
    [
      '00000000-0000-4000-8000-000000000001',
      'admin',
      'admin@company.vn',
      adminHash,
      'Quản trị viên Hệ thống',
    ],
  );

  await pool.query(
    `INSERT INTO users (id, username, email, password_hash, full_name, role, is_active)
     VALUES ($1, $2, $3, $4, $5, 'technician', TRUE)
     ON CONFLICT (id) DO NOTHING`,
    [
      'a1b2c3d4-1111-4222-8333-444455556666',
      'kythuat01',
      'kythuat01@company.vn',
      techHash,
      'Nguyễn Văn An',
    ],
  );
}

if (require.main === module) {
  runMigrationsAndSeed()
    .then(async () => {
      console.log('[FiberPatrol] Migration & seed hoàn tất.');
      await pool.end();
    })
    .catch(async (err) => {
      console.error('[FiberPatrol] Lỗi migration:', err);
      await pool.end();
      process.exit(1);
    });
}
