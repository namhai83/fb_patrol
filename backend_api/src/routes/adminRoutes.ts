import crypto from 'node:crypto';
import fs from 'node:fs/promises';
import path from 'node:path';
import bcrypt from 'bcryptjs';
import type { FastifyInstance, FastifyReply, FastifyRequest } from 'fastify';
import { config } from '../config';
import { pool } from '../db/pool';
import {
  extractBearerFromHeader,
  verifyBearerToken,
  type AuthUser,
} from '../services/authService';
import { sseHub } from '../services/sseHub';
import { asNonEmptyString, sendError } from '../utils/http';

async function requireAdminOrDispatcher(
  request: FastifyRequest,
  reply: FastifyReply,
  allowQueryToken = false,
): Promise<AuthUser | null> {
  let token = extractBearerFromHeader(request.headers.authorization);
  if (!token && allowQueryToken) {
    const query = request.query as Record<string, unknown> | undefined;
    if (query && typeof query.token === 'string' && query.token.trim()) {
      token = query.token.trim();
    }
  }
  if (!token) {
    sendError(
      reply,
      401,
      'UNAUTHORIZED',
      'Vui lòng đăng nhập để truy cập trang quản trị.',
      request.id,
    );
    return null;
  }
  const user = await verifyBearerToken(token);
  if (!user) {
    sendError(
      reply,
      401,
      'UNAUTHORIZED',
      'Phiên đăng nhập không hợp lệ hoặc đã hết hạn.',
      request.id,
    );
    return null;
  }
  if (user.role !== 'admin' && user.role !== 'dispatcher') {
    sendError(
      reply,
      403,
      'FORBIDDEN',
      'Tài khoản không có quyền truy cập chức năng quản lý.',
      request.id,
    );
    return null;
  }
  return user;
}

export async function registerAdminRoutes(app: FastifyInstance): Promise<void> {
  // 1. Danh sách người dùng
  app.get('/api/v1/admin/users', async (request, reply) => {
    const actor = await requireAdminOrDispatcher(request, reply);
    if (!actor) return;

    const res = await pool.query<{
      id: string;
      username: string;
      email: string;
      full_name: string;
      role: string;
      is_active: boolean;
      created_at: Date;
      updated_at: Date;
    }>(
      `SELECT id, username, email, full_name, role, is_active, created_at, updated_at
       FROM users
       ORDER BY created_at ASC`,
    );

    return reply.code(200).send({
      users: res.rows.map((u) => ({
        id: u.id,
        username: u.username,
        email: u.email,
        full_name: u.full_name,
        role: u.role,
        is_active: u.is_active,
        created_at: u.created_at.toISOString(),
        updated_at: u.updated_at.toISOString(),
      })),
    });
  });

  // 2. Cấp quyền truy cập người dùng mới (username, password, role...)
  app.post('/api/v1/admin/users', async (request, reply) => {
    const actor = await requireAdminOrDispatcher(request, reply);
    if (!actor) return;
    if (actor.role !== 'admin') {
      return sendError(
        reply,
        403,
        'FORBIDDEN',
        'Chỉ Quản trị viên (admin) mới được cấp tài khoản mới.',
        request.id,
      );
    }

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
    const b = body as Record<string, unknown>;
    const username = asNonEmptyString(b.username);
    const password = typeof b.password === 'string' ? b.password : '';
    const fullName = asNonEmptyString(b.full_name) ?? username;
    const roleRaw = asNonEmptyString(b.role) ?? 'technician';
    const emailRaw = asNonEmptyString(b.email);

    if (!username || password.length < 6) {
      return sendError(
        reply,
        422,
        'INVALID_USER_INPUT',
        'Tên đăng nhập (username) không được rỗng và mật khẩu phải có ít nhất 6 ký tự.',
        request.id,
      );
    }
    if (
      roleRaw !== 'admin' &&
      roleRaw !== 'dispatcher' &&
      roleRaw !== 'technician'
    ) {
      return sendError(
        reply,
        422,
        'INVALID_ROLE',
        'Vai trò phải là admin, dispatcher hoặc technician.',
        request.id,
      );
    }

    const email = emailRaw ?? `${username.toLowerCase()}@fiberpatrol.local`;
    const dup = await pool.query(
      `SELECT id FROM users WHERE LOWER(username) = LOWER($1) OR LOWER(email) = LOWER($2) LIMIT 1`,
      [username, email],
    );
    if (dup.rows.length > 0) {
      return sendError(
        reply,
        409,
        'USER_ALREADY_EXISTS',
        'Tên đăng nhập hoặc email đã tồn tại trong hệ thống.',
        request.id,
      );
    }

    const id = crypto.randomUUID();
    const passwordHash = await bcrypt.hash(password, 10);
    const isActive = typeof b.is_active === 'boolean' ? b.is_active : true;

    const ins = await pool.query<{
      created_at: Date;
      updated_at: Date;
    }>(
      `INSERT INTO users (id, username, email, password_hash, full_name, role, is_active)
       VALUES ($1, $2, $3, $4, $5, $6, $7)
       RETURNING created_at, updated_at`,
      [id, username, email, passwordHash, fullName, roleRaw, isActive],
    );

    return reply.code(201).send({
      user: {
        id,
        username,
        email,
        full_name: fullName,
        role: roleRaw,
        is_active: isActive,
        created_at: ins.rows[0].created_at.toISOString(),
        updated_at: ins.rows[0].updated_at.toISOString(),
      },
    });
  });

  // 3. Cập nhật quyền / khóa-mở khóa / đổi mật khẩu người dùng
  app.patch<{ Params: { id: string } }>(
    '/api/v1/admin/users/:id',
    async (request, reply) => {
      const actor = await requireAdminOrDispatcher(request, reply);
      if (!actor) return;
      if (actor.role !== 'admin') {
        return sendError(
          reply,
          403,
          'FORBIDDEN',
          'Chỉ Quản trị viên (admin) mới được sửa quyền hoặc khóa tài khoản.',
          request.id,
        );
      }

      const { id } = request.params;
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
      const b = body as Record<string, unknown>;

      const existing = await pool.query<{ id: string }>(
        `SELECT id FROM users WHERE id = $1 LIMIT 1`,
        [id],
      );
      if (existing.rows.length === 0) {
        return sendError(
          reply,
          404,
          'USER_NOT_FOUND',
          'Không tìm thấy người dùng.',
          request.id,
        );
      }

      const fullName = asNonEmptyString(b.full_name);
      const email = asNonEmptyString(b.email);
      const role = asNonEmptyString(b.role);
      const isActive = typeof b.is_active === 'boolean' ? b.is_active : null;
      const newPassword = typeof b.password === 'string' ? b.password : null;

      if (
        role !== null &&
        role !== 'admin' &&
        role !== 'dispatcher' &&
        role !== 'technician'
      ) {
        return sendError(
          reply,
          422,
          'INVALID_ROLE',
          'Vai trò phải là admin, dispatcher hoặc technician.',
          request.id,
        );
      }
      if (newPassword !== null && newPassword.length > 0 && newPassword.length < 6) {
        return sendError(
          reply,
          422,
          'INVALID_PASSWORD',
          'Mật khẩu mới phải có ít nhất 6 ký tự.',
          request.id,
        );
      }

      const passwordHash =
        newPassword && newPassword.length >= 6
          ? await bcrypt.hash(newPassword, 10)
          : null;

      const upd = await pool.query<{
        id: string;
        username: string;
        email: string;
        full_name: string;
        role: string;
        is_active: boolean;
        created_at: Date;
        updated_at: Date;
      }>(
        `UPDATE users
         SET full_name = COALESCE($2, full_name),
             email = COALESCE($3, email),
             role = COALESCE($4, role),
             is_active = COALESCE($5, is_active),
             password_hash = COALESCE($6, password_hash),
             updated_at = NOW()
         WHERE id = $1
         RETURNING id, username, email, full_name, role, is_active, created_at, updated_at`,
        [id, fullName, email, role, isActive, passwordHash],
      );

      if (isActive === false) {
        await pool.query(
          `UPDATE refresh_tokens SET revoked_at = NOW()
           WHERE user_id = $1 AND revoked_at IS NULL`,
          [id],
        );
      }

      const u = upd.rows[0];
      return reply.code(200).send({
        user: {
          id: u.id,
          username: u.username,
          email: u.email,
          full_name: u.full_name,
          role: u.role,
          is_active: u.is_active,
          created_at: u.created_at.toISOString(),
          updated_at: u.updated_at.toISOString(),
        },
      });
    },
  );

  // 4. Danh sách tuyến đang được tuần tra trực tuyến (in_progress & paused)
  app.get('/api/v1/admin/patrols/active', async (request, reply) => {
    const actor = await requireAdminOrDispatcher(request, reply);
    if (!actor) return;

    const res = await pool.query<{
      id: string;
      technician_id: string;
      technician_email: string;
      technician_name: string;
      route_code: string;
      patrol_name: string;
      status: string;
      started_at: Date;
      updated_at: Date;
      active_duration_sec: number;
      total_distance_m: number;
      reference_route_name: string | null;
      gps_count: string;
      photo_count: string;
      latest_lat: number | null;
      latest_lng: number | null;
      latest_recorded_at: Date | null;
    }>(
      `SELECT
         ps.id, ps.technician_id, ps.technician_email, ps.technician_name,
         ps.route_code, ps.patrol_name, ps.status,
         ps.started_at, ps.updated_at, ps.active_duration_sec,
         ps.total_distance_m, ps.reference_route_name,
         (SELECT COUNT(*) FROM gps_points gp WHERE gp.patrol_id = ps.id) AS gps_count,
         (SELECT COUNT(*) FROM patrol_photos pp WHERE pp.patrol_id = ps.id) AS photo_count,
         lp.latitude AS latest_lat,
         lp.longitude AS latest_lng,
         lp.recorded_at AS latest_recorded_at
       FROM patrol_sessions ps
       LEFT JOIN LATERAL (
         SELECT latitude, longitude, recorded_at
         FROM gps_points gp
         WHERE gp.patrol_id = ps.id
         ORDER BY gp.segment_index DESC, gp.sequence_no DESC
         LIMIT 1
       ) lp ON TRUE
       WHERE ps.status IN ('in_progress', 'paused')
       ORDER BY ps.updated_at DESC`,
    );

    return reply.code(200).send({
      patrols: res.rows.map((r) => ({
        id: r.id,
        technician_id: r.technician_id,
        technician_email: r.technician_email,
        technician_name: r.technician_name,
        route_code: r.route_code,
        patrol_name: r.patrol_name,
        status: r.status,
        started_at: r.started_at.toISOString(),
        updated_at: r.updated_at.toISOString(),
        active_duration_sec: r.active_duration_sec,
        total_distance_m: r.total_distance_m,
        reference_route_name: r.reference_route_name,
        gps_count: Number(r.gps_count),
        photo_count: Number(r.photo_count),
        latest_point:
          r.latest_lat !== null && r.latest_lng !== null
            ? {
                latitude: r.latest_lat,
                longitude: r.latest_lng,
                recorded_at: r.latest_recorded_at?.toISOString() ?? null,
              }
            : null,
      })),
    });
  });

  // 5. Lịch sử các phiên đã hoàn tất
  app.get('/api/v1/admin/patrols/history', async (request, reply) => {
    const actor = await requireAdminOrDispatcher(request, reply);
    if (!actor) return;

    const res = await pool.query<{
      id: string;
      technician_name: string;
      technician_email: string;
      route_code: string;
      patrol_name: string;
      status: string;
      started_at: Date;
      ended_at: Date | null;
      submitted_at: Date | null;
      active_duration_sec: number;
      total_distance_m: number;
      server_report_code: string | null;
      gps_point_count: number | null;
      photo_count: number | null;
      summary_note: string | null;
    }>(
      `SELECT
         ps.id, ps.technician_name, ps.technician_email,
         ps.route_code, ps.patrol_name, ps.status,
         ps.started_at, ps.ended_at, ps.submitted_at,
         ps.active_duration_sec, ps.total_distance_m,
         pr.server_report_code, pr.gps_point_count, pr.photo_count,
         COALESCE(pr.summary_note, ps.summary_note) AS summary_note
       FROM patrol_sessions ps
       LEFT JOIN patrol_reports pr ON pr.patrol_id = ps.id
       WHERE ps.status = 'completed'
       ORDER BY COALESCE(ps.submitted_at, ps.updated_at) DESC
       LIMIT 100`,
    );

    return reply.code(200).send({
      patrols: res.rows.map((r) => ({
        id: r.id,
        technician_name: r.technician_name,
        technician_email: r.technician_email,
        route_code: r.route_code,
        patrol_name: r.patrol_name,
        status: r.status,
        started_at: r.started_at.toISOString(),
        ended_at: r.ended_at?.toISOString() ?? null,
        submitted_at: r.submitted_at?.toISOString() ?? null,
        active_duration_sec: r.active_duration_sec,
        total_distance_m: r.total_distance_m,
        server_report_code: r.server_report_code,
        gps_point_count: r.gps_point_count ?? 0,
        photo_count: r.photo_count ?? 0,
        summary_note: r.summary_note,
      })),
    });
  });

  // 6. Chi tiết lộ trình + ảnh hiện trường của 1 phiên tuần tra
  app.get<{ Params: { patrolId: string } }>(
    '/api/v1/admin/patrols/:patrolId/live',
    async (request, reply) => {
      const actor = await requireAdminOrDispatcher(request, reply);
      if (!actor) return;

      const { patrolId } = request.params;
      const sessionRes = await pool.query(
        `SELECT * FROM patrol_sessions WHERE id = $1 LIMIT 1`,
        [patrolId],
      );
      const session = sessionRes.rows[0];
      if (!session) {
        return sendError(
          reply,
          404,
          'PATROL_NOT_FOUND',
          `Không tìm thấy phiên tuần tra ${patrolId}.`,
          request.id,
        );
      }

      const pointsRes = await pool.query<{
        id: string;
        sequence_no: number;
        segment_index: number;
        latitude: number;
        longitude: number;
        altitude: number | null;
        accuracy: number;
        speed: number;
        recorded_at: Date;
      }>(
        `SELECT id, sequence_no, segment_index, latitude, longitude,
                altitude, accuracy, speed, recorded_at
         FROM gps_points
         WHERE patrol_id = $1
         ORDER BY segment_index ASC, sequence_no ASC`,
        [patrolId],
      );

      const photosRes = await pool.query<{
        id: string;
        file_name: string;
        latitude: number;
        longitude: number;
        captured_at: Date;
        watermark_text: string;
        note: string | null;
      }>(
        `SELECT id, file_name, latitude, longitude, captured_at, watermark_text, note
         FROM patrol_photos
         WHERE patrol_id = $1
         ORDER BY captured_at ASC`,
        [patrolId],
      );

      return reply.code(200).send({
        patrol: session,
        points: pointsRes.rows.map((p) => ({
          id: p.id,
          sequence_no: p.sequence_no,
          segment_index: p.segment_index,
          latitude: p.latitude,
          longitude: p.longitude,
          altitude: p.altitude,
          accuracy: p.accuracy,
          speed: p.speed,
          recorded_at: p.recorded_at.toISOString(),
        })),
        photos: photosRes.rows.map((ph) => ({
          id: ph.id,
          file_name: ph.file_name,
          latitude: ph.latitude,
          longitude: ph.longitude,
          captured_at: ph.captured_at.toISOString(),
          watermark_text: ph.watermark_text,
          note: ph.note,
          image_url: `/api/v1/admin/patrols/${patrolId}/photos/${ph.id}/file`,
        })),
      });
    },
  );

  // 7. Trả file ảnh JPEG hiện trường
  app.get<{ Params: { patrolId: string; photoId: string } }>(
    '/api/v1/admin/patrols/:patrolId/photos/:photoId/file',
    async (request, reply) => {
      const actor = await requireAdminOrDispatcher(request, reply, true);
      if (!actor) return;

      const { patrolId, photoId } = request.params;
      const photoRes = await pool.query<{ remote_storage_path: string }>(
        `SELECT remote_storage_path FROM patrol_photos
         WHERE id = $1 AND patrol_id = $2 LIMIT 1`,
        [photoId, patrolId],
      );
      const row = photoRes.rows[0];
      if (!row) {
        return sendError(
          reply,
          404,
          'PHOTO_NOT_FOUND',
          'Không tìm thấy ảnh hiện trường.',
          request.id,
        );
      }

      const absPath = path.resolve(config.uploadDir, row.remote_storage_path);
      if (!absPath.startsWith(config.uploadDir)) {
        return sendError(reply, 403, 'FORBIDDEN', 'Đường dẫn không hợp lệ.', request.id);
      }

      try {
        const bytes = await fs.readFile(absPath);
        return reply.type('image/jpeg').send(bytes);
      } catch {
        return sendError(
          reply,
          404,
          'PHOTO_FILE_MISSING',
          'Không tìm thấy tệp ảnh trên máy chủ.',
          request.id,
        );
      }
    },
  );

  // 8. Stream SSE cập nhật trực tuyến
  app.get('/api/v1/admin/stream', async (request, reply) => {
    const actor = await requireAdminOrDispatcher(request, reply, true);
    if (!actor) return;

    reply.raw.writeHead(200, {
      'Content-Type': 'text/event-stream; charset=utf-8',
      'Cache-Control': 'no-cache, no-transform',
      Connection: 'keep-alive',
      'Access-Control-Allow-Origin': '*',
    });

    const clientId = sseHub.subscribe(reply.raw);
    const heartbeat = setInterval(() => {
      try {
        reply.raw.write(`: keepalive ${Date.now()}\n\n`);
      } catch {
        clearInterval(heartbeat);
      }
    }, 20000);

    request.raw.on('close', () => {
      clearInterval(heartbeat);
      sseHub.unsubscribe(clientId);
    });

    return reply.hijack();
  });
}
