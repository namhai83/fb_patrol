import type { FastifyInstance } from 'fastify';
import { pool } from '../db/pool';
import { sendError } from '../utils/http';

export async function registerHealthRoutes(app: FastifyInstance): Promise<void> {
  app.get('/api/v1/health', async (request, reply) => {
    try {
      await pool.query('SELECT 1');
      return reply.code(200).send({
        status: 'ok',
        service: 'fiberpatrol-internal-api',
        version: '1.0.0',
        database: 'postgresql',
        server_time: new Date().toISOString(),
      });
    } catch (err) {
      return sendError(
        reply,
        503,
        'SERVICE_UNAVAILABLE',
        `Không kết nối được PostgreSQL: ${String(err)}`,
        request.id,
      );
    }
  });
}
