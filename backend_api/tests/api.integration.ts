import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import fs from 'node:fs/promises';
import path from 'node:path';
import { buildApp } from '../src/app';
import { config } from '../src/config';
import { runMigrationsAndSeed } from '../src/db/migrate';
import { pool } from '../src/db/pool';

async function runTests() {
  await runMigrationsAndSeed();
  const app = await buildApp();
  await app.listen({ host: '127.0.0.1', port: 0 });
  const addr = app.server.address();
  const port = typeof addr === 'object' && addr ? addr.port : 0;
  const baseUrl = `http://127.0.0.1:${port}/api/v1`;

  const testPatrolId = `test-patrol-${Date.now()}`;
  const testUserUsername = `kt_test_${Date.now()}`;
  let createdUserId = '';

  try {
    // 1. Health
    const healthRes = await fetch(`${baseUrl}/health`);
    assert.equal(healthRes.status, 200);
    const healthJson = await healthRes.json();
    assert.equal(healthJson.status, 'ok');
    assert.equal(healthJson.database, 'postgresql');

    // 2. Login technician
    const loginRes = await fetch(`${baseUrl}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'kythuat01@company.vn',
        password: 'MatKhauBaoMat123!',
      }),
    });
    assert.equal(loginRes.status, 200);
    const loginJson = await loginRes.json();
    assert.ok(loginJson.access_token);
    assert.ok(loginJson.refresh_token);
    const techToken = loginJson.access_token;
    const techId = loginJson.technician.technician_id;

    // 3. Refresh token
    const refreshRes = await fetch(`${baseUrl}/auth/refresh`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refresh_token: loginJson.refresh_token }),
    });
    assert.equal(refreshRes.status, 200);
    const refreshJson = await refreshRes.json();
    assert.ok(refreshJson.access_token);

    // 4. Upsert patrol (Step 1)
    const nowIso = new Date().toISOString();
    const putRes = await fetch(`${baseUrl}/patrols/${testPatrolId}`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${techToken}`,
      },
      body: JSON.stringify({
        id: testPatrolId,
        technician_id: techId,
        technician_email: 'kythuat01@company.vn',
        technician_name: 'Nguyễn Văn An',
        route_code: 'HN-HP-01',
        patrol_name: 'Kiểm tra tuyến test API',
        status: 'in_progress',
        gps_interval_sec: 10,
        gps_distance_filter_m: 15,
        started_at: nowIso,
        active_duration_sec: 120,
        total_distance_m: 350.5,
        current_segment_index: 0,
      }),
    });
    assert.equal(putRes.status, 201);

    // 5. GPS batch + idempotency (Step 2)
    const pt1Id = `${testPatrolId}-pt1`;
    const pt2Id = `${testPatrolId}-pt2`;
    const gpsPayload = {
      patrol_id: testPatrolId,
      technician_id: techId,
      points: [
        {
          id: pt1Id,
          sequence_no: 1,
          segment_index: 0,
          latitude: 21.028511,
          longitude: 105.804817,
          altitude: 12.3,
          accuracy: 5.0,
          speed: 1.5,
          timestamp: nowIso,
        },
        {
          id: pt2Id,
          sequence_no: 2,
          segment_index: 0,
          latitude: 21.0291,
          longitude: 105.8055,
          altitude: 12.5,
          accuracy: 4.5,
          speed: 1.8,
          timestamp: nowIso,
        },
      ],
    };
    const gpsRes1 = await fetch(`${baseUrl}/patrols/${testPatrolId}/gps-batch`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${techToken}`,
      },
      body: JSON.stringify(gpsPayload),
    });
    assert.equal(gpsRes1.status, 200);
    const gpsJson1 = await gpsRes1.json();
    assert.deepEqual(gpsJson1.accepted_ids, [pt1Id, pt2Id]);

    const gpsRes2 = await fetch(`${baseUrl}/patrols/${testPatrolId}/gps-batch`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${techToken}`,
      },
      body: JSON.stringify(gpsPayload),
    });
    assert.equal(gpsRes2.status, 200);
    const gpsJson2 = await gpsRes2.json();
    assert.deepEqual(gpsJson2.duplicate_ids, [pt1Id, pt2Id]);

    // 6. Upload photo multipart (Step 3)
    const fakeJpeg = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46, 0x49, 0x46, 0xff, 0xd9]);
    const photoSha = crypto.createHash('sha256').update(fakeJpeg).digest('hex');
    const photoId = `${testPatrolId}-ph1`;
    const form = new FormData();
    form.append('file', new Blob([fakeJpeg], { type: 'image/jpeg' }), 'test.jpg');
    form.append(
      'metadata',
      JSON.stringify({
        id: photoId,
        patrol_id: testPatrolId,
        technician_id: techId,
        file_name: 'test.jpg',
        file_size_bytes: fakeJpeg.length,
        file_sha256: photoSha,
        latitude: 21.0291,
        longitude: 105.8055,
        captured_at: nowIso,
        watermark_text: 'Vĩ độ: 21.029100 | Kinh độ: 105.805500',
        exif_written: true,
      }),
    );
    const photoRes = await fetch(`${baseUrl}/patrols/${testPatrolId}/photos`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${techToken}` },
      body: form,
    });
    assert.equal(photoRes.status, 201);
    const photoJson = await photoRes.json();
    assert.equal(photoJson.photo_id, photoId);

    // 7. Admin login & live monitoring check
    const adminLoginRes = await fetch(`${baseUrl}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: 'admin', password: 'Admin@123!' }),
    });
    assert.equal(adminLoginRes.status, 200);
    const adminToken = (await adminLoginRes.json()).access_token;

    const activeRes = await fetch(`${baseUrl}/admin/patrols/active`, {
      headers: { Authorization: `Bearer ${adminToken}` },
    });
    assert.equal(activeRes.status, 200);
    const activeJson = await activeRes.json();
    const foundActive = activeJson.patrols.find((p) => p.id === testPatrolId);
    assert.ok(foundActive);
    assert.equal(foundActive.gps_count, 2);
    assert.equal(foundActive.photo_count, 1);

    const liveRes = await fetch(`${baseUrl}/admin/patrols/${testPatrolId}/live`, {
      headers: { Authorization: `Bearer ${adminToken}` },
    });
    assert.equal(liveRes.status, 200);
    const liveJson = await liveRes.json();
    assert.equal(liveJson.points.length, 2);
    assert.equal(liveJson.photos.length, 1);

    // 8. Admin user creation + lock check
    const createUserRes = await fetch(`${baseUrl}/admin/users`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adminToken}`,
      },
      body: JSON.stringify({
        username: testUserUsername,
        password: 'TestPass123!',
        full_name: 'Kỹ thuật viên Test',
        role: 'technician',
      }),
    });
    assert.equal(createUserRes.status, 201);
    const createdUser = (await createUserRes.json()).user;
    createdUserId = createdUser.id;

    const newLoginRes = await fetch(`${baseUrl}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: testUserUsername, password: 'TestPass123!' }),
    });
    assert.equal(newLoginRes.status, 200);

    // Lock user
    const lockRes = await fetch(`${baseUrl}/admin/users/${createdUserId}`, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adminToken}`,
      },
      body: JSON.stringify({ is_active: false }),
    });
    assert.equal(lockRes.status, 200);

    const lockedLoginRes = await fetch(`${baseUrl}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: testUserUsername, password: 'TestPass123!' }),
    });
    assert.equal(lockedLoginRes.status, 403);

    // 9. Submit report (Step 4)
    const submitRes = await fetch(`${baseUrl}/patrols/${testPatrolId}/submit`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${techToken}`,
      },
      body: JSON.stringify({
        id: `${testPatrolId}-report`,
        patrol_id: testPatrolId,
        technician_id: techId,
        gps_point_count: 2,
        photo_count: 1,
        active_duration_sec: 120,
        total_distance_m: 350.5,
        summary_note: 'Hoàn tất kiểm tra API',
      }),
    });
    assert.equal(submitRes.status, 200);
    const submitJson = await submitRes.json();
    assert.equal(submitJson.status, 'completed');
    assert.ok(submitJson.server_report_code.startsWith('BC-'));

    console.log('[TEST] Tất cả kiểm thử API + PostgreSQL đã PASS!');
  } finally {
    // Cleanup test records and uploaded test photo
    await pool.query(`DELETE FROM patrol_sessions WHERE id = $1`, [testPatrolId]);
    if (createdUserId) {
      await pool.query(`DELETE FROM users WHERE id = $1`, [createdUserId]);
    }
    const now = new Date();
    const yyyy = String(now.getUTCFullYear()).padStart(4, '0');
    const mm = String(now.getUTCMonth() + 1).padStart(2, '0');
    const dd = String(now.getUTCDate()).padStart(2, '0');
    await fs.rm(path.join(config.uploadDir, yyyy, mm, dd, testPatrolId), {
      recursive: true,
      force: true,
    });
    await app.close();
    await pool.end();
  }
}

runTests().catch((err) => {
  console.error('[TEST] FAILED:', err);
  process.exit(1);
});
