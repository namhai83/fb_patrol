import crypto from 'node:crypto';
import jwt from 'jsonwebtoken';
import { config } from '../config';
import { pool } from '../db/pool';
import { sha256Hex } from '../utils/http';

export interface AuthUser {
  id: string;
  username: string;
  email: string;
  fullName: string;
  role: 'admin' | 'dispatcher' | 'technician';
  isActive: boolean;
}

export interface IssuedTokens {
  accessToken: string;
  refreshToken: string;
  expiresAt: Date;
}

export async function issueTokenPair(user: AuthUser): Promise<IssuedTokens> {
  const expiresAt = new Date(Date.now() + config.jwt.accessTtlSec * 1000);
  const accessToken = jwt.sign(
    {
      sub: user.id,
      username: user.username,
      email: user.email,
      role: user.role,
    },
    config.jwt.accessSecret,
    { expiresIn: config.jwt.accessTtlSec },
  );

  const refreshId = crypto.randomUUID();
  const refreshToken = `rt_${crypto.randomBytes(32).toString('hex')}`;
  const refreshExpiresAt = new Date(
    Date.now() + config.jwt.refreshTtlDays * 24 * 60 * 60 * 1000,
  );

  await pool.query(
    `INSERT INTO refresh_tokens (id, user_id, token_hash, expires_at)
     VALUES ($1, $2, $3, $4)`,
    [refreshId, user.id, sha256Hex(refreshToken), refreshExpiresAt.toISOString()],
  );

  return { accessToken, refreshToken, expiresAt };
}

export async function verifyBearerToken(token: string): Promise<AuthUser | null> {
  try {
    const decoded = jwt.verify(token, config.jwt.accessSecret) as jwt.JwtPayload;
    const userId = typeof decoded.sub === 'string' ? decoded.sub : null;
    if (!userId) return null;

    const result = await pool.query<{
      id: string;
      username: string;
      email: string;
      full_name: string;
      role: 'admin' | 'dispatcher' | 'technician';
      is_active: boolean;
    }>(
      `SELECT id, username, email, full_name, role, is_active
       FROM users WHERE id = $1 LIMIT 1`,
      [userId],
    );
    const row = result.rows[0];
    if (!row || !row.is_active) return null;
    return {
      id: row.id,
      username: row.username,
      email: row.email,
      fullName: row.full_name,
      role: row.role,
      isActive: row.is_active,
    };
  } catch {
    return null;
  }
}

export function extractBearerFromHeader(authHeader?: string): string | null {
  if (!authHeader || !authHeader.startsWith('Bearer ')) return null;
  const token = authHeader.slice('Bearer '.length).trim();
  return token.length > 0 ? token : null;
}

export async function rotateRefreshToken(
  rawRefreshToken: string,
): Promise<{ user: AuthUser; tokens: IssuedTokens } | null> {
  const tokenHash = sha256Hex(rawRefreshToken.trim());
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const existing = await client.query<{
      token_id: string;
      user_id: string;
      expires_at: Date;
      revoked_at: Date | null;
      username: string;
      email: string;
      full_name: string;
      role: 'admin' | 'dispatcher' | 'technician';
      is_active: boolean;
    }>(
      `SELECT rt.id AS token_id, rt.user_id, rt.expires_at, rt.revoked_at,
              u.username, u.email, u.full_name, u.role, u.is_active
       FROM refresh_tokens rt
       JOIN users u ON u.id = rt.user_id
       WHERE rt.token_hash = $1
       FOR UPDATE`,
      [tokenHash],
    );

    const row = existing.rows[0];
    if (
      !row ||
      row.revoked_at !== null ||
      new Date(row.expires_at).getTime() <= Date.now() ||
      !row.is_active
    ) {
      await client.query('ROLLBACK');
      return null;
    }

    await client.query(
      `UPDATE refresh_tokens SET revoked_at = NOW() WHERE id = $1`,
      [row.token_id],
    );
    await client.query('COMMIT');

    const user: AuthUser = {
      id: row.user_id,
      username: row.username,
      email: row.email,
      fullName: row.full_name,
      role: row.role,
      isActive: row.is_active,
    };
    const tokens = await issueTokenPair(user);
    return { user, tokens };
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
}
