import Fastify, { type FastifyInstance } from 'fastify';
import cors from '@fastify/cors';
import multipart from '@fastify/multipart';
import { config } from './config';
import { registerAdminRoutes } from './routes/adminRoutes';
import { registerAuthRoutes } from './routes/authRoutes';
import { registerHealthRoutes } from './routes/healthRoutes';
import { registerPatrolRoutes } from './routes/patrolRoutes';
import { sendError } from './utils/http';

export async function buildApp(): Promise<FastifyInstance> {
  const app = Fastify({
    logger: {
      level: 'info',
    },
    bodyLimit: 2 * 1024 * 1024,
  });

  await app.register(cors, {
    origin: true,
    credentials: true,
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
  });

  await app.register(multipart, {
    limits: {
      fileSize: config.maxPhotoBytes + 1024 * 1024,
      files: 2,
      fields: 5,
    },
  });

  // Preserve raw body for webhook HMAC verification
  app.addContentTypeParser(
    'application/json',
    { parseAs: 'buffer' },
    (req, body, done) => {
      const buf = body as Buffer;
      (req as typeof req & { rawBody?: Buffer }).rawBody = buf;
      try {
        const text = buf.toString('utf8');
        if (!text.trim()) {
          done(null, {});
          return;
        }
        done(null, JSON.parse(text));
      } catch {
        const err = new Error('Dữ liệu JSON không hợp lệ.') as Error & {
          statusCode?: number;
          code?: string;
        };
        err.statusCode = 400;
        err.code = 'INVALID_JSON';
        done(err, undefined);
      }
    },
  );

  app.setErrorHandler((err: Error & { statusCode?: number; code?: string }, request, reply) => {
    const statusCode = err.statusCode ?? 500;
    const code =
      err.code === 'FST_ERR_CTP_BODY_TOO_LARGE'
        ? 'PAYLOAD_TOO_LARGE'
        : (err.code ?? (statusCode === 400 ? 'INVALID_JSON' : 'INTERNAL_SERVER_ERROR'));
    return sendError(
      reply,
      statusCode,
      code,
      err.message || 'Lỗi xử lý nội bộ trên API Server.',
      request.id,
    );
  });

  app.setNotFoundHandler((request, reply) => {
    return sendError(
      reply,
      404,
      'NOT_FOUND',
      `Không tìm thấy endpoint ${request.method} ${request.url}.`,
      request.id,
    );
  });

  await registerHealthRoutes(app);
  await registerAuthRoutes(app);
  await registerPatrolRoutes(app);
  await registerAdminRoutes(app);

  return app;
}
