import path from 'node:path';
import dotenv from 'dotenv';

dotenv.config({ path: path.resolve(process.cwd(), '.env') });

export const config = {
  host: process.env.HOST ?? '0.0.0.0',
  port: Number(process.env.PORT ?? 8080),
  pg: {
    host: process.env.PGHOST ?? 'localhost',
    port: Number(process.env.PGPORT ?? 5432),
    database: process.env.PGDATABASE ?? 'postgres',
    user: process.env.PGUSER ?? 'namhai',
    password: process.env.PGPASSWORD ?? 'namhai9090',
  },
  jwt: {
    accessSecret: process.env.JWT_ACCESS_SECRET ?? 'fp_dev_access_secret_change_in_prod_2026',
    refreshSecret: process.env.JWT_REFRESH_SECRET ?? 'fp_dev_refresh_secret_change_in_prod_2026',
    accessTtlSec: Number(process.env.ACCESS_TOKEN_TTL_SEC ?? 28800),
    refreshTtlDays: Number(process.env.REFRESH_TOKEN_TTL_DAYS ?? 30),
  },
  webhookSecret: process.env.WEBHOOK_SECRET ?? 'whsec_sample_7f9a2b4c8d1e6f3a0b5c9d2e4f8a1b3c',
  uploadDir: path.resolve(process.cwd(), process.env.UPLOAD_DIR ?? './uploads'),
  maxGpsBatchBytes: Number(process.env.MAX_GPS_BATCH_BYTES ?? 512 * 1024),
  maxPhotoBytes: Number(process.env.MAX_PHOTO_BYTES ?? 10 * 1024 * 1024),
};
