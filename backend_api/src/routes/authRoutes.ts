import bcrypt from 'bcryptjs';
import type { FastifyInstance } from 'fastify';
import { pool } from '../db/pool';
import {
  issueTokenPair,
  rotateRefreshToken,
  type AuthUser,
} from '../services/authService';
import { asNonEmptyString, sendError } from '../utils/http';

export async function registerAuthRoutes(app: FastifyInstance): Promise<void> {
  app.post('/api/v1/auth/login', async (request, reply) => {
    const body = request.body;
    if (!body || typeof body !== 'object' || Array.isArray(body)) {
      return sendError(
        reply,
        400,
        'INVALID_JSON',
        'Dữ liệu JSON không hợp lệ.',
        request.id,
      );
    }

    const record = body as Record<string, unknown>;
    // Mobile app sends `email`; Web Admin may send `username` or `email`
    const identifier =
      asNonEmptyString(record.email) ?? asNonEmptyString(record.username);
    const password = typeof record.password === 'string' ? record.password : '';

    if (!identifier || !password) {
      return sendError(
        reply,
        400,
        'MISSING_CREDENTIALS',
        'Thiếu tên đăng nhập/email hoặc mật khẩu.',
        request.id,
      );
    }

    const res = await pool.query<{
      id: string;
      username: string;
      email: string;
      password_hash: string;
      full_name: string;
      role: 'admin' | 'dispatcher' | 'technician';
      is_active: boolean;
    }>(
      `SELECT id, username, email, password_hash, full_name, role, is_active
       FROM users
       WHERE LOWER(email) = LOWER($1) OR LOWER(username) = LOWER($1)
       LIMIT 1`,
      [identifier],
    );

    const row = res.rows[0];
    if (!row) {
      return sendError(
        reply,
        401,
        'INVALID_CREDENTIALS',
        'Tài khoản hoặc mật khẩu không chính xác.',
        request.id,
      );
    }

    if (!row.is_active) {
      return sendError(
        reply,
        403,
        'ACCOUNT_DISABLED',
        'Tài khoản đã bị khóa. Vui lòng liên hệ quản trị viên.',
        request.id,
      );
    }

    const ok = await bcrypt.compare(password, row.password_hash);
    if (!ok) {
      return sendError(
        reply,
        401,
        'INVALID_CREDENTIALS',
        'Tài khoản hoặc mật khẩu không chính xác.',
        request.id,
      );
    }

    const user: AuthUser = {
      id: row.id,
      username: row.username,
      email: row.email,
      fullName: row.full_name,
      role: row.role,
      isActive: row.is_active,
    };
    const tokens = await issueTokenPair(user);

    return reply.code(200).send({
      access_token: tokens.accessToken,
      refresh_token: tokens.refreshToken,
      token_type: 'Bearer',
      expires_at: tokens.expiresAt.toISOString(),
      technician: {
        technician_id: user.id,
        technician_email: user.email,
        technician_name: user.fullName,
        username: user.username,
        role: user.role,
      },
    });
  });

  app.post('/api/v1/auth/refresh', async (request, reply) => {
    const body = request.body;
    if (!body || typeof body !== 'object' || Array.isArray(body)) {
      return sendError(
        reply,
        400,
        'INVALID_JSON',
        'Dữ liệu JSON không hợp lệ.',
        request.id,
      );
    }

    const refreshToken = asNonEmptyString(
      (body as Record<string, unknown>).refresh_token,
    );
    if (!refreshToken) {
      return sendError(
        reply,
        401,
        'INVALID_REFRESH_TOKEN',
        'Refresh token không hợp lệ.',
        request.id,
      );
    }

    const rotated = await rotateRefreshToken(refreshToken);
    if (!rotated) {
      return sendError(
        reply,
        401,
        'REFRESH_TOKEN_EXPIRED',
        'Phiên đăng nhập đã hết hạn, bị thu hồi hoặc tài khoản đã bị khóa.',
        request.id,
      );
    }

    return reply.code(200).send({
      access_token: rotated.tokens.accessToken,
      refresh_token: rotated.tokens.refreshToken,
      token_type: 'Bearer',
      expires_at: rotated.tokens.expiresAt.toISOString(),
    });
  });
}
