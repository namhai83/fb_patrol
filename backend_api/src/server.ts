import { buildApp } from './app';
import { config } from './config';
import { runMigrationsAndSeed } from './db/migrate';
import { pool } from './db/pool';

async function main(): Promise<void> {
  await runMigrationsAndSeed();
  const app = await buildApp();

  await app.listen({
    host: config.host,
    port: config.port,
  });

  console.log(
    `[FiberPatrol API Server] Listening at http://${config.host}:${config.port}/api/v1`,
  );

  const shutdown = async () => {
    await app.close();
    await pool.end();
    process.exit(0);
  };

  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
}

main().catch(async (err) => {
  console.error('[FiberPatrol API Server] Startup failed:', err);
  await pool.end();
  process.exit(1);
});
