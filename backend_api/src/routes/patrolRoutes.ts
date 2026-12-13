import crypto from 'node:crypto';
import fs from 'node:fs/promises';
import path from 'node:path';
import type { FastifyInstance, FastifyReply, FastifyRequest } from 'fastify';
import { config } from '../config';
import { pool } from '../db/pool';
import {
  extractBearerFromHeader,
  verifyBearerToken,
  type AuthUser,
} from '../services/authService';
import { sseHub } from '../services/sseHub';
import {
  asFiniteNum,
  asInt,
  asIsoDateTime,
  asNonEmptyString,
  asString,
  constantTimeEquals,
  isValidJpegBytes,
  sendError,
  sha256Hex,
} from '../utils/http';

async function requireAuth(
  request: FastifyRequest,
  reply: FastifyReply,
): Promise<AuthUser | null> {
  const token = extractBearerFromHeader(request.headers.authorization);
  if (!token) {
    sendError(
      reply,
      401,
      'UNAUTHORIZED',
      'Access Token không hợp lệ hoặc đã hết hạn.',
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
      'Access Token không hợp lệ, đã hết hạn hoặc tài khoản đã bị khóa.',
      request.id,
    );
    return null;
  }
  return user;
}

export async function registerPatrolRoutes(app: FastifyInstance): Promise<void> {
  // 1. PUT /api/v1/patrols/:patrolId
  app.put<{ Params: { patrolId: string } }>(
    '/api/v1/patrols/:patrolId',
    async (request, reply) => {
      const authUser = await requireAuth(request, reply);
      if (!authUser) return;

      const { patrolId } = request.params;
      const body = request.body;
      if (!body || typeof body !== 'object' || Array.isArray(body)) {
        return sendError(
          reply,
          400,
          'INVALID_JSON',
          'Thân JSON phiên tuần tra không hợp lệ.',
          request.id,
        );
      }
      const b = body as Record<string, unknown>;

      const requiredFields = [
        'id',
        'technician_id',
        'technician_email',
        'technician_name',
        'route_code',
        'patrol_name',
        'status',
        'gps_interval_sec',
        'gps_distance_filter_m',
        'started_at',
        'active_duration_sec',
        'total_distance_m',
        'current_segment_index',
      ];
      for (const field of requiredFields) {
        if (!(field in b) || b[field] === null || b[field] === undefined) {
          return sendError(
            reply,
            400,
            'MISSING_FIELD',
            `Thiếu trường bắt buộc: ${field}.`,
            request.id,
            { field },
          );
        }
      }

      const bodyId = asNonEmptyString(b.id);
      if (!bodyId) {
        return sendError(
          reply,
          422,
          'INVALID_FIELD_TYPE',
          'Trường id phải là chuỗi không rỗng.',
          request.id,
          { field: 'id' },
        );
      }
      if (bodyId !== patrolId) {
        return sendError(
          reply,
          422,
          'PATROL_ID_MISMATCH',
          'Trường id trong payload không khớp path {patrol_id}.',
          request.id,
        );
      }

      const technicianId = asNonEmptyString(b.technician_id);
      if (!technicianId) {
        return sendError(
          reply,
          422,
          'INVALID_FIELD_TYPE',
          'Trường technician_id phải là chuỗi không rỗng.',
          request.id,
          { field: 'technician_id' },
        );
      }
      if (technicianId !== authUser.id) {
        return sendError(
          reply,
          403,
          'FORBIDDEN',
          'Không có quyền tạo hoặc cập nhật phiên tuần tra của kỹ thuật viên khác.',
          request.id,
        );
      }

      const technicianEmail = asNonEmptyString(b.technician_email);
      const technicianName = asNonEmptyString(b.technician_name);
      const routeCode = asNonEmptyString(b.route_code);
      const patrolName = asNonEmptyString(b.patrol_name);
      const startedAt = asIsoDateTime(b.started_at);
      const pausedAt = b.paused_at == null ? null : asIsoDateTime(b.paused_at);
      const endedAt = b.ended_at == null ? null : asIsoDateTime(b.ended_at);
      const validInitialNote =
        b.initial_note == null || typeof b.initial_note === 'string';
      const validRefRouteName =
        b.reference_route_name == null || typeof b.reference_route_name === 'string';

      if (
        !technicianEmail ||
        !technicianName ||
        !routeCode ||
        !patrolName ||
        !startedAt ||
        (b.paused_at != null && !pausedAt) ||
        (b.ended_at != null && !endedAt) ||
        !validInitialNote ||
        !validRefRouteName
      ) {
        return sendError(
          reply,
          422,
          'INVALID_FIELD_TYPE',
          'Kiểu dữ liệu hoặc định dạng thời gian trong payload không hợp lệ.',
          request.id,
        );
      }

      const status = asNonEmptyString(b.status);
      if (status !== 'in_progress' && status !== 'paused') {
        return sendError(
          reply,
          422,
          'INVALID_STATUS',
          'PUT /patrols/{patrol_id} chỉ nhận trạng thái in_progress hoặc paused.',
          request.id,
          { status: b.status },
        );
      }

      const intervalSec = asInt(b.gps_interval_sec);
      const distanceFilter = asFiniteNum(b.gps_distance_filter_m);
      const activeDuration = asInt(b.active_duration_sec);
      const totalDistance = asFiniteNum(b.total_distance_m);
      const segmentIdx = asInt(b.current_segment_index);

      if (
        intervalSec === null ||
        intervalSec <= 0 ||
        distanceFilter === null ||
        distanceFilter < 0 ||
        activeDuration === null ||
        activeDuration < 0 ||
        totalDistance === null ||
        totalDistance < 0 ||
        segmentIdx === null ||
        segmentIdx < 0
      ) {
        return sendError(
          reply,
          422,
          'INVALID_METRICS',
          'Tham số thời gian, khoảng cách hoặc segment_index không hợp lệ.',
          request.id,
        );
      }

      const existingRes = await pool.query<{
        technician_id: string;
        status: string;
      }>(`SELECT technician_id, status FROM patrol_sessions WHERE id = $1 LIMIT 1`, [
        patrolId,
      ]);
      const existing = existingRes.rows[0];
      if (existing) {
        if (existing.technician_id !== authUser.id) {
          return sendError(
            reply,
            403,
            'FORBIDDEN',
            'Không có quyền truy cập phiên tuần tra của kỹ thuật viên khác.',
            request.id,
          );
        }
        if (existing.status === 'completed') {
          return sendError(
            reply,
            409,
            'PATROL_ALREADY_COMPLETED',
            'Phiên tuần tra này đã được chốt completed trên máy chủ, không thể hạ cấp.',
            request.id,
          );
        }
      }

      const isNew = !existing;
      await pool.query(
        `INSERT INTO patrol_sessions (
           id, technician_id, technician_email, technician_name,
           route_code, patrol_name, status,
           gps_interval_sec, gps_distance_filter_m,
           started_at, paused_at, ended_at,
           active_duration_sec, total_distance_m, current_segment_index,
           initial_note, reference_route_name, updated_at
         ) VALUES (
           $1, $2, $3, $4,
           $5, $6, $7,
           $8, $9,
           $10, $11, $12,
           $13, $14, $15,
           $16, $17, NOW()
         )
         ON CONFLICT (id) DO UPDATE SET
           technician_email = EXCLUDED.technician_email,
           technician_name = EXCLUDED.technician_name,
           route_code = EXCLUDED.route_code,
           patrol_name = EXCLUDED.patrol_name,
           status = EXCLUDED.status,
           gps_interval_sec = EXCLUDED.gps_interval_sec,
           gps_distance_filter_m = EXCLUDED.gps_distance_filter_m,
           paused_at = EXCLUDED.paused_at,
           ended_at = EXCLUDED.ended_at,
           active_duration_sec = EXCLUDED.active_duration_sec,
           total_distance_m = EXCLUDED.total_distance_m,
           current_segment_index = EXCLUDED.current_segment_index,
           initial_note = EXCLUDED.initial_note,
           reference_route_name = EXCLUDED.reference_route_name,
           updated_at = NOW()`,
        [
          patrolId,
          technicianId,
          technicianEmail,
          technicianName,
          routeCode,
          patrolName,
          status,
          intervalSec,
          distanceFilter,
          startedAt.toISOString(),
          pausedAt ? pausedAt.toISOString() : null,
          endedAt ? endedAt.toISOString() : null,
          activeDuration,
          totalDistance,
          segmentIdx,
          (b.initial_note as string | null | undefined) ?? null,
          (b.reference_route_name as string | null | undefined) ?? null,
        ],
      );

      sseHub.broadcast('patrol_upserted', {
        patrol_id: patrolId,
        status,
        route_code: routeCode,
        patrol_name: patrolName,
        technician_name: technicianName,
      });

      return reply.code(isNew ? 201 : 200).send({
        patrol_id: patrolId,
        status,
        server_received_at: new Date().toISOString(),
      });
    },
  );

  // 2. POST /api/v1/patrols/:patrolId/gps-batch
  app.post<{ Params: { patrolId: string } }>(
    '/api/v1/patrols/:patrolId/gps-batch',
    async (request, reply) => {
      const authUser = await requireAuth(request, reply);
      if (!authUser) return;

      const contentLengthHeader = request.headers['content-length'];
      if (contentLengthHeader && Number(contentLengthHeader) > config.maxGpsBatchBytes) {
        return sendError(
          reply,
          413,
          'PAYLOAD_TOO_LARGE',
          'Lô GPS vượt quá kích thước cho phép của máy chủ.',
          request.id,
          { max_bytes: config.maxGpsBatchBytes },
        );
      }

      const { patrolId } = request.params;
      const sessionRes = await pool.query<{
        technician_id: string;
        status: string;
      }>(`SELECT technician_id, status FROM patrol_sessions WHERE id = $1 LIMIT 1`, [
        patrolId,
      ]);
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
      if (session.technician_id !== authUser.id) {
        return sendError(
          reply,
          403,
          'FORBIDDEN',
          'Không có quyền đẩy tọa độ GPS cho phiên tuần tra của người khác.',
          request.id,
        );
      }
      if (session.status === 'completed') {
        return sendError(
          reply,
          409,
          'PATROL_ALREADY_COMPLETED',
          'Phiên tuần tra đã chốt completed, không thể thêm GPS.',
          request.id,
        );
      }

      const body = request.body;
      if (
        !body ||
        typeof body !== 'object' ||
        Array.isArray(body) ||
        !Array.isArray((body as Record<string, unknown>).points)
      ) {
        return sendError(
          reply,
          400,
          'INVALID_JSON',
          'Payload gps-batch thiếu danh sách points hợp lệ.',
          request.id,
        );
      }

      const b = body as Record<string, unknown>;
      const rawByteLen = Buffer.byteLength(JSON.stringify(b), 'utf8');
      if (rawByteLen > config.maxGpsBatchBytes) {
        return sendError(
          reply,
          413,
          'PAYLOAD_TOO_LARGE',
          'Lô GPS vượt quá kích thước cho phép của máy chủ.',
          request.id,
          { max_bytes: config.maxGpsBatchBytes, actual_bytes: rawByteLen },
        );
      }

      if (b.technician_id !== undefined && b.technician_id !== null) {
        const payloadTechId = asNonEmptyString(b.technician_id);
        if (!payloadTechId) {
          return sendError(
            reply,
            422,
            'INVALID_FIELD_TYPE',
            'Trường technician_id phải là chuỗi không rỗng.',
            request.id,
          );
        }
        if (payloadTechId !== authUser.id) {
          return sendError(
            reply,
            403,
            'FORBIDDEN',
            'technician_id trong payload không khớp tài khoản đang đăng nhập.',
            request.id,
          );
        }
      }

      if (b.patrol_id != null && b.patrol_id !== patrolId) {
        return sendError(
          reply,
          422,
          'PATROL_ID_MISMATCH',
          'patrol_id trong body không khớp URL.',
          request.id,
        );
      }

      const pointsRaw = b.points as unknown[];
      interface ValidatedPoint {
        id: string;
        sequenceNo: number;
        segmentIndex: number;
        latitude: number;
        longitude: number;
        altitude: number | null;
        accuracy: number;
        speed: number;
        timestampIso: string;
      }
      const validated: ValidatedPoint[] = [];

      for (const item of pointsRaw) {
        if (!item || typeof item !== 'object' || Array.isArray(item)) {
          return sendError(
            reply,
            422,
            'INVALID_POINT',
            'Phần tử GPS không đúng cấu trúc JSON.',
            request.id,
          );
        }
        const pt = item as Record<string, unknown>;
        const id = asNonEmptyString(pt.id);
        const seq = asInt(pt.sequence_no);
        const seg = asInt(pt.segment_index);
        const lat = asFiniteNum(pt.latitude);
        const lng = asFiniteNum(pt.longitude);
        const alt = pt.altitude == null ? null : asFiniteNum(pt.altitude);
        const accuracy = asFiniteNum(pt.accuracy);
        const speed = asFiniteNum(pt.speed);
        const ts = asIsoDateTime(pt.timestamp);

        if (
          !id ||
          seq === null ||
          seq < 1 ||
          seg === null ||
          seg < 0 ||
          lat === null ||
          lat < -90 ||
          lat > 90 ||
          lng === null ||
          lng < -180 ||
          lng > 180 ||
          (pt.altitude != null && alt === null) ||
          accuracy === null ||
          accuracy < 0 ||
          speed === null ||
          speed < 0 ||
          !ts
        ) {
          return sendError(
            reply,
            422,
            'INVALID_WGS84_OR_POINT',
            'Tọa độ GPS nằm ngoài miền WGS84 hoặc thiếu trường hợp lệ.',
            request.id,
          );
        }
        validated.push({
          id,
          sequenceNo: seq,
          segmentIndex: seg,
          latitude: lat,
          longitude: lng,
          altitude: alt,
          accuracy,
          speed,
          timestampIso: ts.toISOString(),
        });
      }

      const acceptedIds: string[] = [];
      const duplicateIds: string[] = [];

      if (validated.length > 0) {
        const client = await pool.connect();
        try {
          await client.query('BEGIN');
          for (const pt of validated) {
            const ins = await client.query<{ id: string }>(
              `INSERT INTO gps_points (
                 id, patrol_id, sequence_no, segment_index,
                 latitude, longitude, altitude, accuracy, speed, recorded_at
               ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
               ON CONFLICT (id) DO NOTHING
               RETURNING id`,
              [
                pt.id,
                patrolId,
                pt.sequenceNo,
                pt.segmentIndex,
                pt.latitude,
                pt.longitude,
                pt.altitude,
                pt.accuracy,
                pt.speed,
                pt.timestampIso,
              ],
            );
            if (ins.rows.length > 0) {
              acceptedIds.push(pt.id);
            } else {
              duplicateIds.push(pt.id);
            }
          }
          await client.query(
            `UPDATE patrol_sessions SET updated_at = NOW() WHERE id = $1`,
            [patrolId],
          );
          await client.query('COMMIT');
        } catch (err) {
          await client.query('ROLLBACK');
          throw err;
        } finally {
          client.release();
        }

        if (acceptedIds.length > 0) {
          const lastPt = validated[validated.length - 1];
          sseHub.broadcast('gps_batch', {
            patrol_id: patrolId,
            added_count: acceptedIds.length,
            latest_point: {
              latitude: lastPt.latitude,
              longitude: lastPt.longitude,
              recorded_at: lastPt.timestampIso,
            },
          });
        }
      }

      return reply.code(200).send({
        patrol_id: patrolId,
        accepted_ids: acceptedIds,
        duplicate_ids: duplicateIds,
        server_received_at: new Date().toISOString(),
      });
    },
  );

  // 3. POST /api/v1/patrols/:patrolId/photos
  app.post<{ Params: { patrolId: string } }>(
    '/api/v1/patrols/:patrolId/photos',
    async (request, reply) => {
      const authUser = await requireAuth(request, reply);
      if (!authUser) return;

      const { patrolId } = request.params;
      const sessionRes = await pool.query<{
        technician_id: string;
        status: string;
      }>(`SELECT technician_id, status FROM patrol_sessions WHERE id = $1 LIMIT 1`, [
        patrolId,
      ]);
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
      if (session.technician_id !== authUser.id) {
        return sendError(
          reply,
          403,
          'FORBIDDEN',
          'Không có quyền tải ảnh lên phiên tuần tra của người khác.',
          request.id,
        );
      }
      if (session.status === 'completed') {
        return sendError(
          reply,
          409,
          'PATROL_ALREADY_COMPLETED',
          'Phiên tuần tra đã chốt completed, không thể tải thêm ảnh.',
          request.id,
        );
      }

      if (!request.isMultipart()) {
        return sendError(
          reply,
          400,
          'INVALID_MULTIPART',
          'Yêu cầu Content-Type multipart/form-data hợp lệ.',
          request.id,
        );
      }

      let fileBytes: Buffer | null = null;
      let metadataRaw: string | null = null;

      try {
        const parts = request.parts();
        for await (const part of parts) {
          if (part.fieldname === 'file' && part.type === 'file') {
            const buf = await part.toBuffer();
            if (buf.length > config.maxPhotoBytes) {
              return sendError(
                reply,
                413,
                'PHOTO_TOO_LARGE',
                'Ảnh vượt quá dung lượng tối đa máy chủ cho phép. Không thể tải ảnh này lên.',
                request.id,
                { max_bytes: config.maxPhotoBytes, actual_bytes: buf.length },
              );
            }
            fileBytes = buf;
          } else if (part.fieldname === 'metadata') {
            if (part.type === 'file') {
              metadataRaw = (await part.toBuffer()).toString('utf8');
            } else {
              metadataRaw = String(part.value);
            }
          }
        }
      } catch {
        return sendError(
          reply,
          400,
          'INVALID_MULTIPART',
          'Nội dung multipart/form-data không hợp lệ.',
          request.id,
        );
      }

      if (!fileBytes || metadataRaw === null) {
        return sendError(
          reply,
          400,
          'MISSING_MULTIPART_PARTS',
          'Thiếu phần file hoặc metadata trong multipart/form-data.',
          request.id,
        );
      }

      let metadata: Record<string, unknown>;
      try {
        const parsed = JSON.parse(metadataRaw) as unknown;
        if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
          throw new Error('not object');
        }
        metadata = parsed as Record<string, unknown>;
      } catch {
        return sendError(
          reply,
          400,
          'INVALID_METADATA_JSON',
          'Metadata ảnh không đúng định dạng JSON.',
          request.id,
        );
      }

      const photoId = asNonEmptyString(metadata.id);
      const metaPatrolId = asNonEmptyString(metadata.patrol_id);
      const techId = asNonEmptyString(metadata.technician_id);
      const fileName = asNonEmptyString(metadata.file_name);
      const declaredSize = asInt(metadata.file_size_bytes);
      const declaredSha = asNonEmptyString(metadata.file_sha256);
      const lat = asFiniteNum(metadata.latitude);
      const lng = asFiniteNum(metadata.longitude);
      const alt = metadata.altitude == null ? null : asFiniteNum(metadata.altitude);
      const capturedAt = asIsoDateTime(metadata.captured_at);
      const watermarkText = asString(metadata.watermark_text);
      const exifWritten =
        metadata.exif_written == null ? true : metadata.exif_written;
      const validNote = metadata.note == null || typeof metadata.note === 'string';

      if (techId && techId !== authUser.id) {
        return sendError(
          reply,
          403,
          'FORBIDDEN',
          'technician_id trong metadata ảnh không khớp tài khoản đăng nhập.',
          request.id,
        );
      }

      if (
        !photoId ||
        metaPatrolId !== patrolId ||
        !techId ||
        !fileName ||
        declaredSize === null ||
        declaredSize <= 0 ||
        !declaredSha ||
        lat === null ||
        lat < -90 ||
        lat > 90 ||
        lng === null ||
        lng < -180 ||
        lng > 180 ||
        (metadata.altitude != null && alt === null) ||
        !capturedAt ||
        watermarkText === null ||
        typeof exifWritten !== 'boolean' ||
        !validNote
      ) {
        return sendError(
          reply,
          422,
          'INVALID_PHOTO_METADATA',
          'Metadata ảnh thiếu trường hoặc ngoài miền tọa độ WGS84.',
          request.id,
        );
      }

      if (fileBytes.length === 0 || fileBytes.length !== declaredSize) {
        return sendError(
          reply,
          422,
          'FILE_SIZE_MISMATCH',
          'Kích thước nhị phân ảnh không khớp file_size_bytes.',
          request.id,
          {
            photo_id: photoId,
            expected_size: declaredSize,
            actual_size: fileBytes.length,
          },
        );
      }

      if (!isValidJpegBytes(fileBytes)) {
        return sendError(
          reply,
          422,
          'INVALID_JPEG_FORMAT',
          'Tệp ảnh tải lên không đúng định dạng JPEG hợp lệ (thiếu SOI/EOI 0xFF 0xD8 ... 0xFF 0xD9).',
          request.id,
          { photo_id: photoId },
        );
      }

      const actualSha256 = sha256Hex(fileBytes);
      const expectedSha256 = declaredSha.toLowerCase();
      if (actualSha256 !== expectedSha256) {
        return sendError(
          reply,
          422,
          'SHA256_MISMATCH',
          'Mã kiểm tra SHA-256 của ảnh tải lên không khớp với dữ liệu nhị phân.',
          request.id,
          {
            photo_id: photoId,
            expected_sha256: expectedSha256,
            actual_sha256: actualSha256,
          },
        );
      }

      const existingPhoto = await pool.query<{
        id: string;
        remote_storage_path: string;
      }>(
        `SELECT id, remote_storage_path FROM patrol_photos WHERE id = $1 LIMIT 1`,
        [photoId],
      );
      if (existingPhoto.rows[0]) {
        return reply.code(200).send({
          photo_id: existingPhoto.rows[0].id,
          patrol_id: patrolId,
          remote_storage_path: existingPhoto.rows[0].remote_storage_path,
          status: 'stored',
          server_received_at: new Date().toISOString(),
        });
      }

      const yyyy = String(capturedAt.getUTCFullYear()).padStart(4, '0');
      const mm = String(capturedAt.getUTCMonth() + 1).padStart(2, '0');
      const dd = String(capturedAt.getUTCDate()).padStart(2, '0');
      const remotePath = `${yyyy}/${mm}/${dd}/${patrolId}/${photoId}.jpg`;
      const absPath = path.join(config.uploadDir, remotePath);
      await fs.mkdir(path.dirname(absPath), { recursive: true });
      await fs.writeFile(absPath, fileBytes);

      await pool.query(
        `INSERT INTO patrol_photos (
           id, patrol_id, technician_id, file_name, file_size_bytes,
           file_sha256, remote_storage_path, latitude, longitude, altitude,
           captured_at, watermark_text, exif_written, note
         ) VALUES (
           $1, $2, $3, $4, $5,
           $6, $7, $8, $9, $10,
           $11, $12, $13, $14
         )`,
        [
          photoId,
          patrolId,
          techId,
          fileName,
          fileBytes.length,
          actualSha256,
          remotePath,
          lat,
          lng,
          alt,
          capturedAt.toISOString(),
          watermarkText,
          exifWritten,
          (metadata.note as string | null | undefined) ?? null,
        ],
      );

      sseHub.broadcast('photo_uploaded', {
        patrol_id: patrolId,
        photo_id: photoId,
        latitude: lat,
        longitude: lng,
        captured_at: capturedAt.toISOString(),
      });

      return reply.code(201).send({
        photo_id: photoId,
        patrol_id: patrolId,
        remote_storage_path: remotePath,
        status: 'stored',
        server_received_at: new Date().toISOString(),
      });
    },
  );

  // 4. POST /api/v1/patrols/:patrolId/submit
  app.post<{ Params: { patrolId: string } }>(
    '/api/v1/patrols/:patrolId/submit',
    async (request, reply) => {
      const authUser = await requireAuth(request, reply);
      if (!authUser) return;

      const { patrolId } = request.params;
      const sessionRes = await pool.query<{
        technician_id: string;
        status: string;
      }>(`SELECT technician_id, status FROM patrol_sessions WHERE id = $1 LIMIT 1`, [
        patrolId,
      ]);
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
      if (session.technician_id !== authUser.id) {
        return sendError(
          reply,
          403,
          'FORBIDDEN',
          'Không có quyền gửi báo cáo cho phiên tuần tra của người khác.',
          request.id,
        );
      }

      const body = request.body;
      if (!body || typeof body !== 'object' || Array.isArray(body)) {
        return sendError(
          reply,
          400,
          'INVALID_JSON',
          'Payload gửi báo cáo không đúng định dạng JSON.',
          request.id,
        );
      }
      const b = body as Record<string, unknown>;

      if (b.technician_id !== undefined && b.technician_id !== null) {
        const payloadTechId = asNonEmptyString(b.technician_id);
        if (!payloadTechId) {
          return sendError(
            reply,
            422,
            'INVALID_FIELD_TYPE',
            'Trường technician_id phải là chuỗi không rỗng.',
            request.id,
          );
        }
        if (payloadTechId !== authUser.id) {
          return sendError(
            reply,
            403,
            'FORBIDDEN',
            'technician_id trong báo cáo không khớp tài khoản đăng nhập.',
            request.id,
          );
        }
      }

      const reportId = asNonEmptyString(b.id);
      const bodyPatrolId = asNonEmptyString(b.patrol_id);
      const expectedGpsCount = asInt(b.gps_point_count);
      const expectedPhotoCount = asInt(b.photo_count);
      const activeDuration =
        b.active_duration_sec == null ? 0 : asInt(b.active_duration_sec);
      const totalDistance =
        b.total_distance_m == null ? 0 : asFiniteNum(b.total_distance_m);
      const startedAt = b.started_at == null ? null : asIsoDateTime(b.started_at);
      const endedAt = b.ended_at == null ? null : asIsoDateTime(b.ended_at);
      const submittedAt =
        b.submitted_at == null ? null : asIsoDateTime(b.submitted_at);
      const validSummaryNote =
        b.summary_note == null || typeof b.summary_note === 'string';
      const validPhotos =
        b.photos == null ||
        (Array.isArray(b.photos) &&
          b.photos.every((p) => p && typeof p === 'object' && !Array.isArray(p)));

      if (
        !reportId ||
        bodyPatrolId !== patrolId ||
        expectedGpsCount === null ||
        expectedGpsCount < 0 ||
        expectedPhotoCount === null ||
        expectedPhotoCount < 0 ||
        activeDuration === null ||
        activeDuration < 0 ||
        totalDistance === null ||
        totalDistance < 0 ||
        (b.started_at != null && !startedAt) ||
        (b.ended_at != null && !endedAt) ||
        (b.submitted_at != null && !submittedAt) ||
        !validSummaryNote ||
        !validPhotos
      ) {
        return sendError(
          reply,
          400,
          'INVALID_SUBMIT_PAYLOAD',
          'Payload gửi báo cáo thiếu hoặc sai kiểu trường dữ liệu.',
          request.id,
        );
      }

      const existingReportRes = await pool.query<{
        id: string;
        server_report_code: string;
        ingested_at: Date;
      }>(
        `SELECT id, server_report_code, ingested_at FROM patrol_reports WHERE patrol_id = $1 LIMIT 1`,
        [patrolId],
      );
      const existingReport = existingReportRes.rows[0];
      if (existingReport) {
        if (existingReport.id === reportId) {
          return reply.code(200).send({
            patrol_id: patrolId,
            report_id: reportId,
            status: 'completed',
            server_report_code: existingReport.server_report_code,
            ingested_at: existingReport.ingested_at.toISOString(),
          });
        }
        return sendError(
          reply,
          409,
          'REPORT_ALREADY_SUBMITTED',
          'Phiên tuần tra đã được gửi báo cáo trước đó với ID khác.',
          request.id,
        );
      }

      const countsRes = await pool.query<{
        gps_count: string;
        photo_count: string;
      }>(
        `SELECT
           (SELECT COUNT(*) FROM gps_points WHERE patrol_id = $1) AS gps_count,
           (SELECT COUNT(*) FROM patrol_photos WHERE patrol_id = $1) AS photo_count`,
        [patrolId],
      );
      const actualGpsCount = Number(countsRes.rows[0].gps_count);
      const actualPhotoCount = Number(countsRes.rows[0].photo_count);

      if (
        actualGpsCount !== expectedGpsCount ||
        actualPhotoCount !== expectedPhotoCount
      ) {
        return sendError(
          reply,
          422,
          'COUNT_MISMATCH',
          'Số lượng tọa độ GPS hoặc ảnh chưa khớp dữ liệu đã tải lên máy chủ.',
          request.id,
          {
            expected: {
              gps_point_count: expectedGpsCount,
              photo_count: expectedPhotoCount,
            },
            actual: {
              gps_point_count: actualGpsCount,
              photo_count: actualPhotoCount,
            },
          },
        );
      }

      const now = new Date();
      const yyyymmdd = `${now.getUTCFullYear()}${String(now.getUTCMonth() + 1).padStart(2, '0')}${String(now.getUTCDate()).padStart(2, '0')}`;
      const seqRes = await pool.query<{ nextval: string }>(
        `SELECT nextval('patrol_report_code_seq')`,
      );
      const seqStr = String(seqRes.rows[0].nextval).padStart(4, '0');
      const reportCode = `BC-${yyyymmdd}-${seqStr}`;

      const client = await pool.connect();
      let ingestedAtIso = now.toISOString();
      try {
        await client.query('BEGIN');
        await client.query(
          `UPDATE patrol_sessions
           SET status = 'completed',
               ended_at = COALESCE($2, ended_at),
               submitted_at = COALESCE($3, NOW()),
               summary_note = COALESCE($4, summary_note),
               active_duration_sec = GREATEST(active_duration_sec, $5),
               total_distance_m = GREATEST(total_distance_m, $6),
               updated_at = NOW()
           WHERE id = $1`,
          [
            patrolId,
            endedAt ? endedAt.toISOString() : null,
            submittedAt ? submittedAt.toISOString() : null,
            (b.summary_note as string | null | undefined) ?? null,
            activeDuration,
            totalDistance,
          ],
        );

        const insReport = await client.query<{ ingested_at: Date }>(
          `INSERT INTO patrol_reports (
             id, patrol_id, technician_id, server_report_code,
             gps_point_count, photo_count, active_duration_sec, total_distance_m,
             summary_note, started_at, ended_at, submitted_at
           ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
           RETURNING ingested_at`,
          [
            reportId,
            patrolId,
            authUser.id,
            reportCode,
            expectedGpsCount,
            expectedPhotoCount,
            activeDuration,
            totalDistance,
            (b.summary_note as string | null | undefined) ?? null,
            startedAt ? startedAt.toISOString() : null,
            endedAt ? endedAt.toISOString() : null,
            submittedAt ? submittedAt.toISOString() : now.toISOString(),
          ],
        );
        ingestedAtIso = insReport.rows[0].ingested_at.toISOString();
        await client.query('COMMIT');
      } catch (err) {
        await client.query('ROLLBACK');
        throw err;
      } finally {
        client.release();
      }

      sseHub.broadcast('patrol_completed', {
        patrol_id: patrolId,
        report_id: reportId,
        server_report_code: reportCode,
      });

      return reply.code(200).send({
        patrol_id: patrolId,
        report_id: reportId,
        status: 'completed',
        server_report_code: reportCode,
        ingested_at: ingestedAtIso,
      });
    },
  );

  // 5. Webhook (tùy chọn cho Supabase Staging)
  const webhookHandler = async (request: FastifyRequest, reply: FastifyReply) => {
    const signature = request.headers['x-webhook-signature'];
    if (typeof signature !== 'string' || !signature) {
      return sendError(
        reply,
        401,
        'MISSING_SIGNATURE',
        'Thiếu header X-Webhook-Signature.',
        request.id,
      );
    }

    const rawBody = (request as FastifyRequest & { rawBody?: Buffer }).rawBody;
    const payloadBuffer =
      rawBody ?? Buffer.from(JSON.stringify(request.body ?? {}), 'utf8');
    const expectedSig =
      'sha256=' +
      crypto
        .createHmac('sha256', config.webhookSecret)
        .update(payloadBuffer)
        .digest('hex');

    if (!constantTimeEquals(signature, expectedSig)) {
      return sendError(
        reply,
        401,
        'INVALID_WEBHOOK_SIGNATURE',
        'Chữ ký X-Webhook-Signature HMAC-SHA256 không hợp lệ.',
        request.id,
      );
    }

    const body = request.body;
    if (!body || typeof body !== 'object' || Array.isArray(body)) {
      return sendError(
        reply,
        400,
        'INVALID_JSON',
        'Payload webhook không đúng định dạng JSON.',
        request.id,
      );
    }
    const b = body as Record<string, unknown>;
    const webhookId = asNonEmptyString(b.webhook_id) ?? crypto.randomUUID();
    const patrolId =
      asNonEmptyString(b.patrol_id) ??
      asNonEmptyString((b.record as Record<string, unknown> | undefined)?.id) ??
      'unknown';

    const existing = await pool.query(
      `SELECT webhook_id FROM webhook_events WHERE webhook_id = $1 LIMIT 1`,
      [webhookId],
    );
    if (existing.rows.length > 0) {
      return reply.code(200).send({
        status: 'already_ingested',
        patrol_id: patrolId,
        webhook_id: webhookId,
      });
    }

    await pool.query(
      `INSERT INTO webhook_events (webhook_id, patrol_id, payload) VALUES ($1, $2, $3)`,
      [webhookId, patrolId, JSON.stringify(b)],
    );

    return reply.code(200).send({
      status: 'ingested',
      patrol_id: patrolId,
      webhook_id: webhookId,
      cleanup_dispatched: true,
    });
  };

  app.post('/api/v1/webhook/patrol-completed', webhookHandler);
  app.post('/api/v1/webhooks/supabase/patrol-completed', webhookHandler);
}
