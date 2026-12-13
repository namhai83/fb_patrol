import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:mock_server/mock_server.dart';
import 'package:test/test.dart';

Future<({int statusCode, Map<String, dynamic> body})> _sendJsonRequest({
  required HttpClient client,
  required String method,
  required String url,
  Map<String, String>? headers,
  Object? jsonBody,
}) async {
  final HttpClientRequest req = await client.openUrl(method, Uri.parse(url));
  req.headers.set(HttpHeaders.acceptHeader, 'application/json');
  headers?.forEach(req.headers.set);
  if (jsonBody != null) {
    req.headers.contentType = ContentType.json;
    req.add(utf8.encode(jsonEncode(jsonBody)));
  }
  final HttpClientResponse res = await req.close();
  final String text = await utf8.decoder.bind(res).join();
  final Map<String, dynamic> decoded =
      jsonDecode(text) as Map<String, dynamic>;
  return (statusCode: res.statusCode, body: decoded);
}

Future<({int statusCode, Map<String, dynamic> body})> _sendMultipartPhoto({
  required HttpClient client,
  required String url,
  required String accessToken,
  required String photoId,
  required Uint8List imageBytes,
  required Map<String, dynamic> metadata,
}) async {
  const String boundary = '----FiberPatrolTestBoundary123';
  final BytesBuilder bodyBuilder = BytesBuilder();
  bodyBuilder.add(
    utf8.encode(
      '--$boundary\r\n'
      'Content-Disposition: form-data; name="file"; filename="$photoId.jpg"\r\n'
      'Content-Type: image/jpeg\r\n\r\n',
    ),
  );
  bodyBuilder.add(imageBytes);
  bodyBuilder.add(
    utf8.encode(
      '\r\n--$boundary\r\n'
      'Content-Disposition: form-data; name="metadata"\r\n'
      'Content-Type: application/json; charset=utf-8\r\n\r\n'
      '${jsonEncode(metadata)}\r\n'
      '--$boundary--\r\n',
    ),
  );

  final HttpClientRequest req = await client.postUrl(Uri.parse(url));
  req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $accessToken');
  req.headers.set(
    HttpHeaders.contentTypeHeader,
    'multipart/form-data; boundary=$boundary',
  );
  req.add(bodyBuilder.takeBytes());

  final HttpClientResponse res = await req.close();
  final String text = await utf8.decoder.bind(res).join();
  return (
    statusCode: res.statusCode,
    body: jsonDecode(text) as Map<String, dynamic>,
  );
}

void main() {
  late MockDirectServer server;
  late HttpClient client;

  const String patrolId = '550e8400-e29b-41d4-a716-446655440000';
  const String techId = 'a1b2c3d4-1111-4222-8333-444455556666';
  const String photoId = '9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d';

  setUp(() async {
    server = MockDirectServer();
    await server.start();
    client = HttpClient();
  });

  tearDown(() async {
    client.close(force: true);
    await server.stop();
  });

  Future<({String accessToken, String refreshToken})> login() async {
    final res = await _sendJsonRequest(
      client: client,
      method: 'POST',
      url: '${server.apiV1BaseUrl}/auth/login',
      jsonBody: <String, dynamic>{
        'email': 'kythuat01@company.vn',
        'password': 'MatKhauBaoMat123!',
      },
    );
    expect(res.statusCode, 200);
    return (
      accessToken: res.body['access_token'] as String,
      refreshToken: res.body['refresh_token'] as String,
    );
  }

  test('Full 7-endpoint DirectServerSyncAdapter flow & idempotency', () async {
    // 1. GET /health (both root and /api/v1)
    final healthRoot = await _sendJsonRequest(
      client: client,
      method: 'GET',
      url: '${server.baseUrl}/health',
    );
    expect(healthRoot.statusCode, 200);
    expect(healthRoot.body['status'], 'ok');

    server.maintenanceMode = true;
    final healthMaint = await _sendJsonRequest(
      client: client,
      method: 'GET',
      url: '${server.apiV1BaseUrl}/health',
    );
    expect(healthMaint.statusCode, 503);
    expect((healthMaint.body['error'] as Map)['code'], 'SERVICE_UNAVAILABLE');
    server.maintenanceMode = false;

    // 2. POST /auth/login & 3. POST /auth/refresh
    final badLogin = await _sendJsonRequest(
      client: client,
      method: 'POST',
      url: '${server.apiV1BaseUrl}/auth/login',
      jsonBody: <String, dynamic>{
        'email': 'kythuat01@company.vn',
        'password': 'wrong',
      },
    );
    expect(badLogin.statusCode, 401);

    final tokens = await login();
    final refreshed = await _sendJsonRequest(
      client: client,
      method: 'POST',
      url: '${server.apiV1BaseUrl}/auth/refresh',
      jsonBody: <String, dynamic>{'refresh_token': tokens.refreshToken},
    );
    expect(refreshed.statusCode, 200);
    final String accessToken = refreshed.body['access_token'] as String;
    expect(accessToken, isNot(tokens.accessToken));

    // 4. PUT /patrols/{patrol_id}
    final Map<String, dynamic> patrolBody = <String, dynamic>{
      'id': patrolId,
      'technician_id': techId,
      'technician_email': 'kythuat01@company.vn',
      'technician_name': 'Nguyễn Văn An',
      'route_code': 'TUYEN-HN-HP-01',
      'patrol_name': 'Tuần tra tuyến HN-HP',
      'initial_note': 'Ghi chú ban đầu',
      'reference_route_name': null,
      'status': 'in_progress',
      'gps_interval_sec': 10,
      'gps_distance_filter_m': 15.0,
      'started_at': '2026-11-29T07:00:00.000Z',
      'paused_at': null,
      'ended_at': null,
      'active_duration_sec': 0,
      'total_distance_m': 0.0,
      'current_segment_index': 0,
    };

    final putCreate = await _sendJsonRequest(
      client: client,
      method: 'PUT',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId',
      headers: <String, String>{'Authorization': 'Bearer $accessToken'},
      jsonBody: patrolBody,
    );
    expect(putCreate.statusCode, 201);
    expect(putCreate.body['status'], 'in_progress');

    final putUpdate = await _sendJsonRequest(
      client: client,
      method: 'PUT',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId',
      headers: <String, String>{'Authorization': 'Bearer $accessToken'},
      jsonBody: <String, dynamic>{...patrolBody, 'status': 'paused'},
    );
    expect(putUpdate.statusCode, 200);
    expect(putUpdate.body['status'], 'paused');

    // Reject completed status in Step 1 PUT
    final putCompletedRejected = await _sendJsonRequest(
      client: client,
      method: 'PUT',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId',
      headers: <String, String>{'Authorization': 'Bearer $accessToken'},
      jsonBody: <String, dynamic>{...patrolBody, 'status': 'completed'},
    );
    expect(putCompletedRejected.statusCode, 422);

    // 5. POST /patrols/{patrol_id}/gps-batch (accepted + duplicate_ids)
    final Map<String, dynamic> gpsPayload = <String, dynamic>{
      'patrol_id': patrolId,
      'points': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'c7b8d9e0-1234-4567-89ab-012345678901',
          'sequence_no': 1,
          'segment_index': 0,
          'latitude': 21.028511,
          'longitude': 105.804817,
          'altitude': 14.2,
          'accuracy': 4.8,
          'speed': 5.2,
          'timestamp': '2026-11-29T07:00:10.000Z',
        },
        <String, dynamic>{
          'id': 'd8c9e0f1-2345-4678-9abc-123456789012',
          'sequence_no': 2,
          'segment_index': 0,
          'latitude': 21.028655,
          'longitude': 105.804940,
          'altitude': 14.5,
          'accuracy': 4.2,
          'speed': 6.1,
          'timestamp': '2026-11-29T07:00:20.000Z',
        },
      ],
    };

    final gpsFirst = await _sendJsonRequest(
      client: client,
      method: 'POST',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId/gps-batch',
      headers: <String, String>{'Authorization': 'Bearer $accessToken'},
      jsonBody: gpsPayload,
    );
    expect(gpsFirst.statusCode, 200);
    expect(gpsFirst.body['accepted_ids'], hasLength(2));
    expect(gpsFirst.body['duplicate_ids'], isEmpty);

    final gpsSecond = await _sendJsonRequest(
      client: client,
      method: 'POST',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId/gps-batch',
      headers: <String, String>{'Authorization': 'Bearer $accessToken'},
      jsonBody: gpsPayload,
    );
    expect(gpsSecond.statusCode, 200);
    expect(gpsSecond.body['accepted_ids'], isEmpty);
    expect(gpsSecond.body['duplicate_ids'], hasLength(2));

    // 6. POST /patrols/{patrol_id}/photos (SHA-256 mismatch -> 422, valid -> 201, duplicate -> 200)
    final Uint8List fakeJpegBytes = Uint8List.fromList(
      <int>[0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4, 0xFF, 0xD9],
    );
    final String validSha = sha256.convert(fakeJpegBytes).toString();
    final Map<String, dynamic> photoMeta = <String, dynamic>{
      'id': photoId,
      'patrol_id': patrolId,
      'technician_id': techId,
      'file_name': '$photoId.jpg',
      'file_size_bytes': fakeJpegBytes.length,
      'file_sha256': validSha,
      'latitude': 21.029120,
      'longitude': 105.805310,
      'altitude': 15.0,
      'captured_at': '2026-11-29T07:22:15.000Z',
      'watermark_text': 'Vĩ độ: 21.029120 | Kinh độ: 105.805310\n29/11/2026 14:22:15',
      'exif_written': true,
      'note': 'Cột 14',
    };

    final badShaRes = await _sendMultipartPhoto(
      client: client,
      url: '${server.apiV1BaseUrl}/patrols/$patrolId/photos',
      accessToken: accessToken,
      photoId: photoId,
      imageBytes: fakeJpegBytes,
      metadata: <String, dynamic>{
        ...photoMeta,
        'file_sha256': '0' * 64,
      },
    );
    expect(badShaRes.statusCode, 422);
    expect((badShaRes.body['error'] as Map)['code'], 'SHA256_MISMATCH');

    final okPhotoRes = await _sendMultipartPhoto(
      client: client,
      url: '${server.apiV1BaseUrl}/patrols/$patrolId/photos',
      accessToken: accessToken,
      photoId: photoId,
      imageBytes: fakeJpegBytes,
      metadata: photoMeta,
    );
    expect(okPhotoRes.statusCode, 201);
    expect(okPhotoRes.body['status'], 'stored');
    expect(
      okPhotoRes.body['remote_storage_path'],
      '2026/11/29/$patrolId/$photoId.jpg',
    );

    final dupPhotoRes = await _sendMultipartPhoto(
      client: client,
      url: '${server.apiV1BaseUrl}/patrols/$patrolId/photos',
      accessToken: accessToken,
      photoId: photoId,
      imageBytes: fakeJpegBytes,
      metadata: photoMeta,
    );
    expect(dupPhotoRes.statusCode, 200);

    // 7. POST /patrols/{patrol_id}/submit (count mismatch -> 422, valid -> 200, post-complete PUT -> 409)
    final Map<String, dynamic> submitBase = <String, dynamic>{
      'id': 'f47ac10b-58cc-4372-a567-0e02b2c3d479',
      'patrol_id': patrolId,
      'technician_id': techId,
      'technician_email': 'kythuat01@company.vn',
      'technician_name': 'Nguyễn Văn An',
      'route_code': 'TUYEN-HN-HP-01',
      'patrol_name': 'Tuần tra tuyến HN-HP',
      'initial_note': 'Ghi chú ban đầu',
      'reference_route_name': null,
      'started_at': '2026-11-29T07:00:00.000Z',
      'ended_at': '2026-11-29T09:15:30.000Z',
      'active_duration_sec': 7800,
      'total_distance_m': 6420.5,
      'gps_point_count': 99,
      'photo_count': 1,
      'summary_note': 'Hoàn thành tốt',
      'submitted_at': '2026-11-29T09:16:10.123Z',
      'photos': <Map<String, dynamic>>[],
    };

    final countMismatchRes = await _sendJsonRequest(
      client: client,
      method: 'POST',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId/submit',
      headers: <String, String>{'Authorization': 'Bearer $accessToken'},
      jsonBody: submitBase,
    );
    expect(countMismatchRes.statusCode, 422);
    expect((countMismatchRes.body['error'] as Map)['code'], 'COUNT_MISMATCH');

    final submitOk = await _sendJsonRequest(
      client: client,
      method: 'POST',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId/submit',
      headers: <String, String>{'Authorization': 'Bearer $accessToken'},
      jsonBody: <String, dynamic>{...submitBase, 'gps_point_count': 2},
    );
    expect(submitOk.statusCode, 200);
    expect(submitOk.body['status'], 'completed');
    expect(submitOk.body['server_report_code'], startsWith('BC-'));

    // Immutability 409 check after completed
    final putAfterComplete = await _sendJsonRequest(
      client: client,
      method: 'PUT',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId',
      headers: <String, String>{'Authorization': 'Bearer $accessToken'},
      jsonBody: patrolBody,
    );
    expect(putAfterComplete.statusCode, 409);
  });

  test('Webhook HMAC-SHA256 verification and idempotency', () async {
    final Map<String, dynamic> webhookPayload = <String, dynamic>{
      'event_type': 'patrol.completed',
      'webhook_id': 'wh_test_1',
      'sent_at': '2026-11-29T09:16:10.450Z',
      'schema': 'public',
      'table': 'patrol_sessions',
      'type': 'UPDATE',
      'record': <String, dynamic>{
        'id': patrolId,
        'status': 'completed',
        'gps_point_count': 2,
        'photo_count': 1,
      },
      'old_record': <String, dynamic>{
        'id': patrolId,
        'status': 'in_progress',
      },
    };
    final Uint8List rawBytes =
        Uint8List.fromList(utf8.encode(jsonEncode(webhookPayload)));
    final String validSig =
        'sha256=${Hmac(sha256, utf8.encode(server.webhookSecret)).convert(rawBytes)}';

    // Invalid signature -> 401
    final HttpClientRequest badReq = await client.postUrl(
      Uri.parse('${server.baseUrl}/webhook/patrol-completed'),
    );
    badReq.headers.contentType = ContentType.json;
    badReq.headers.set('X-Webhook-Signature', 'sha256=deadbeef');
    badReq.add(rawBytes);
    final HttpClientResponse badRes = await badReq.close();
    expect(badRes.statusCode, 401);
    await badRes.drain<void>();

    // Valid signature -> 202 Accepted
    final HttpClientRequest okReq = await client.postUrl(
      Uri.parse('${server.baseUrl}/webhook/patrol-completed'),
    );
    okReq.headers.contentType = ContentType.json;
    okReq.headers.set('X-Webhook-Signature', validSig);
    okReq.add(rawBytes);
    final HttpClientResponse okRes = await okReq.close();
    expect(okRes.statusCode, 202);
    final Map<String, dynamic> okJson =
        jsonDecode(await utf8.decoder.bind(okRes).join()) as Map<String, dynamic>;
    expect(okJson['status'], 'queued');
    expect(okJson['patrol_id'], patrolId);
    expect(server.receivedWebhooks, hasLength(1));

    // Duplicate delivery -> 200 already_ingested
    final HttpClientRequest dupReq = await client.postUrl(
      Uri.parse('${server.apiV1BaseUrl}/webhooks/supabase/patrol-completed'),
    );
    dupReq.headers.contentType = ContentType.json;
    dupReq.headers.set('X-Webhook-Signature', validSig);
    dupReq.add(rawBytes);
    final HttpClientResponse dupRes = await dupReq.close();
    expect(dupRes.statusCode, 200);
    final Map<String, dynamic> dupJson =
        jsonDecode(await utf8.decoder.bind(dupRes).join()) as Map<String, dynamic>;
    expect(dupJson['status'], 'already_ingested');
  });

  test('GPS batch 413 payload limit and WGS84 422 validation', () async {
    final tokens = await login();
    server.maxGpsBatchBytes = 120;

    await _sendJsonRequest(
      client: client,
      method: 'PUT',
      url: '${server.baseUrl}/patrols/$patrolId',
      headers: <String, String>{'Authorization': 'Bearer ${tokens.accessToken}'},
      jsonBody: <String, dynamic>{
        'id': patrolId,
        'technician_id': techId,
        'technician_email': 'kythuat01@company.vn',
        'technician_name': 'Nguyễn Văn An',
        'route_code': 'TUYEN-01',
        'patrol_name': 'Test',
        'status': 'in_progress',
        'gps_interval_sec': 10,
        'gps_distance_filter_m': 15.0,
        'started_at': '2026-11-29T07:00:00.000Z',
        'active_duration_sec': 0,
        'total_distance_m': 0.0,
        'current_segment_index': 0,
      },
    );

    final tooLarge = await _sendJsonRequest(
      client: client,
      method: 'POST',
      url: '${server.baseUrl}/patrols/$patrolId/gps-batch',
      headers: <String, String>{'Authorization': 'Bearer ${tokens.accessToken}'},
      jsonBody: <String, dynamic>{
        'patrol_id': patrolId,
        'points': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'c7b8d9e0-1234-4567-89ab-012345678901',
            'sequence_no': 1,
            'segment_index': 0,
            'latitude': 21.0,
            'longitude': 105.8,
            'accuracy': 5.0,
            'speed': 1.0,
            'timestamp': '2026-11-29T07:00:10.000Z',
          },
        ],
      },
    );
    expect(tooLarge.statusCode, 413);

    server.maxGpsBatchBytes = 512 * 1024;
    final badCoords = await _sendJsonRequest(
      client: client,
      method: 'POST',
      url: '${server.baseUrl}/patrols/$patrolId/gps-batch',
      headers: <String, String>{'Authorization': 'Bearer ${tokens.accessToken}'},
      jsonBody: <String, dynamic>{
        'patrol_id': patrolId,
        'points': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'c7b8d9e0-1234-4567-89ab-012345678901',
            'sequence_no': 1,
            'segment_index': 0,
            'latitude': 95.0,
            'longitude': 105.8,
            'accuracy': 5.0,
            'speed': 1.0,
            'timestamp': '2026-11-29T07:00:10.000Z',
          },
        ],
      },
    );
    expect(badCoords.statusCode, 422);
  });

  test('Malformed JSON field types return 400/422 ErrorResponse (never 500)',
      () async {
    final tokens = await login();
    final Map<String, String> authHeaders = <String, String>{
      'Authorization': 'Bearer ${tokens.accessToken}',
    };

    final Map<String, dynamic> validPatrol = <String, dynamic>{
      'id': patrolId,
      'technician_id': techId,
      'technician_email': 'kythuat01@company.vn',
      'technician_name': 'Nguyễn Văn An',
      'route_code': 'TUYEN-01',
      'patrol_name': 'Tuần tra kiểm thử',
      'status': 'in_progress',
      'gps_interval_sec': 10,
      'gps_distance_filter_m': 15.0,
      'started_at': '2026-11-29T07:00:00.000Z',
      'active_duration_sec': 0,
      'total_distance_m': 0.0,
      'current_segment_index': 0,
    };

    // PUT /patrols/{id} with non-string status (123), non-string technician_id, non-int interval
    for (final Map<String, dynamic> badPatrol in <Map<String, dynamic>>[
      <String, dynamic>{...validPatrol, 'status': 123},
      <String, dynamic>{...validPatrol, 'technician_id': 999},
      <String, dynamic>{...validPatrol, 'gps_interval_sec': '10'},
      <String, dynamic>{...validPatrol, 'gps_interval_sec': 10.5},
      <String, dynamic>{...validPatrol, 'total_distance_m': 'not_a_num'},
      <String, dynamic>{...validPatrol, 'started_at': 1700000000},
    ]) {
      final res = await _sendJsonRequest(
        client: client,
        method: 'PUT',
        url: '${server.apiV1BaseUrl}/patrols/$patrolId',
        headers: authHeaders,
        jsonBody: badPatrol,
      );
      expect(res.statusCode, anyOf(400, 422));
      expect(res.statusCode, isNot(500));
      expect(res.body['error'], isA<Map<String, dynamic>>());
      expect(res.body['request_id'], isA<String>());
    }

    // Create valid patrol first for downstream endpoint checks
    final createRes = await _sendJsonRequest(
      client: client,
      method: 'PUT',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId',
      headers: authHeaders,
      jsonBody: validPatrol,
    );
    expect(createRes.statusCode, 201);

    // POST /patrols/{id}/gps-batch with string latitude, non-int sequence_no, bad technician_id
    final Map<String, dynamic> validPoint = <String, dynamic>{
      'id': 'c7b8d9e0-1234-4567-89ab-012345678901',
      'sequence_no': 1,
      'segment_index': 0,
      'latitude': 21.028511,
      'longitude': 105.804817,
      'altitude': 14.2,
      'accuracy': 4.8,
      'speed': 5.2,
      'timestamp': '2026-11-29T07:00:10.000Z',
    };

    for (final Map<String, dynamic> badGpsBody in <Map<String, dynamic>>[
      <String, dynamic>{
        'patrol_id': patrolId,
        'points': <Map<String, dynamic>>[
          <String, dynamic>{...validPoint, 'latitude': '21.0'},
        ],
      },
      <String, dynamic>{
        'patrol_id': patrolId,
        'points': <Map<String, dynamic>>[
          <String, dynamic>{...validPoint, 'sequence_no': '1'},
        ],
      },
      <String, dynamic>{
        'patrol_id': patrolId,
        'points': <Map<String, dynamic>>[
          <String, dynamic>{...validPoint, 'sequence_no': 1.5},
        ],
      },
      <String, dynamic>{
        'patrol_id': patrolId,
        'technician_id': 42,
        'points': <Map<String, dynamic>>[validPoint],
      },
    ]) {
      final res = await _sendJsonRequest(
        client: client,
        method: 'POST',
        url: '${server.apiV1BaseUrl}/patrols/$patrolId/gps-batch',
        headers: authHeaders,
        jsonBody: badGpsBody,
      );
      expect(res.statusCode, anyOf(400, 422));
      expect(res.statusCode, isNot(500));
      expect(res.body['error'], isA<Map<String, dynamic>>());
    }

    // POST /patrols/{id}/photos with malformed metadata field types
    final Uint8List validJpeg = Uint8List.fromList(
      <int>[0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4, 0xFF, 0xD9],
    );
    final String validJpegSha = sha256.convert(validJpeg).toString();
    final badPhotoMetaRes = await _sendMultipartPhoto(
      client: client,
      url: '${server.apiV1BaseUrl}/patrols/$patrolId/photos',
      accessToken: tokens.accessToken,
      photoId: photoId,
      imageBytes: validJpeg,
      metadata: <String, dynamic>{
        'id': photoId,
        'patrol_id': patrolId,
        'technician_id': techId,
        'file_name': '$photoId.jpg',
        'file_size_bytes': '${validJpeg.length}',
        'file_sha256': validJpegSha,
        'latitude': '21.029120',
        'longitude': 105.805310,
        'captured_at': '2026-11-29T07:22:15.000Z',
        'watermark_text': 'Lat/Lng',
      },
    );
    expect(badPhotoMetaRes.statusCode, 422);
    expect(
      (badPhotoMetaRes.body['error'] as Map)['code'],
      'INVALID_PHOTO_METADATA',
    );

    // POST /patrols/{id}/submit with non-int gps_point_count
    final badSubmitRes = await _sendJsonRequest(
      client: client,
      method: 'POST',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId/submit',
      headers: authHeaders,
      jsonBody: <String, dynamic>{
        'id': 'f47ac10b-58cc-4372-a567-0e02b2c3d479',
        'patrol_id': patrolId,
        'technician_id': techId,
        'gps_point_count': '0',
        'photo_count': 0,
      },
    );
    expect(badSubmitRes.statusCode, 400);
    expect(badSubmitRes.body['error'], isA<Map<String, dynamic>>());

    // POST /auth/login & /auth/refresh & /webhook with malformed types
    final badLoginType = await _sendJsonRequest(
      client: client,
      method: 'POST',
      url: '${server.apiV1BaseUrl}/auth/login',
      jsonBody: <String, dynamic>{'email': 123, 'password': true},
    );
    expect(badLoginType.statusCode, 400);

    final badRefreshType = await _sendJsonRequest(
      client: client,
      method: 'POST',
      url: '${server.apiV1BaseUrl}/auth/refresh',
      jsonBody: <String, dynamic>{'refresh_token': 123},
    );
    expect(badRefreshType.statusCode, 401);

    final Map<String, dynamic> badWebhookPayload = <String, dynamic>{
      'webhook_id': 12345,
      'record': <String, dynamic>{'id': patrolId, 'status': 'completed'},
    };
    final Uint8List whBytes =
        Uint8List.fromList(utf8.encode(jsonEncode(badWebhookPayload)));
    final String whSig =
        'sha256=${Hmac(sha256, utf8.encode(server.webhookSecret)).convert(whBytes)}';
    final HttpClientRequest whReq = await client.postUrl(
      Uri.parse('${server.baseUrl}/webhook/patrol-completed'),
    );
    whReq.headers.contentType = ContentType.json;
    whReq.headers.set('X-Webhook-Signature', whSig);
    whReq.add(whBytes);
    final HttpClientResponse whRes = await whReq.close();
    expect(whRes.statusCode, 400);
    await whRes.drain<void>();
  });

  test('Non-JPEG bytes uploaded to /photos return 422 INVALID_JPEG_FORMAT',
      () async {
    final tokens = await login();
    await _sendJsonRequest(
      client: client,
      method: 'PUT',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId',
      headers: <String, String>{'Authorization': 'Bearer ${tokens.accessToken}'},
      jsonBody: <String, dynamic>{
        'id': patrolId,
        'technician_id': techId,
        'technician_email': 'kythuat01@company.vn',
        'technician_name': 'Nguyễn Văn An',
        'route_code': 'TUYEN-01',
        'patrol_name': 'Kiểm thử ảnh JPEG',
        'status': 'in_progress',
        'gps_interval_sec': 10,
        'gps_distance_filter_m': 15.0,
        'started_at': '2026-11-29T07:00:00.000Z',
        'active_duration_sec': 0,
        'total_distance_m': 0.0,
        'current_segment_index': 0,
      },
    );

    final List<Uint8List> invalidPayloads = <Uint8List>[
      Uint8List.fromList(utf8.encode('NOT_A_JPEG_FILE')),
      Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF]), // < 4 bytes
      Uint8List.fromList(<int>[0xFF, 0xD8, 0x01, 0x02, 0x00, 0x00]), // missing EOI
    ];

    for (final Uint8List badBytes in invalidPayloads) {
      final String matchingSha = sha256.convert(badBytes).toString();
      final res = await _sendMultipartPhoto(
        client: client,
        url: '${server.apiV1BaseUrl}/patrols/$patrolId/photos',
        accessToken: tokens.accessToken,
        photoId: photoId,
        imageBytes: badBytes,
        metadata: <String, dynamic>{
          'id': photoId,
          'patrol_id': patrolId,
          'technician_id': techId,
          'file_name': '$photoId.jpg',
          'file_size_bytes': badBytes.length,
          'file_sha256': matchingSha,
          'latitude': 21.029120,
          'longitude': 105.805310,
          'captured_at': '2026-11-29T07:22:15.000Z',
          'watermark_text': 'Vĩ độ: 21.029120 | Kinh độ: 105.805310',
        },
      );
      expect(res.statusCode, 422);
      expect((res.body['error'] as Map)['code'], 'INVALID_JPEG_FORMAT');
    }
  });

  test('Cross-technician patrol access or mutation returns 403 FORBIDDEN',
      () async {
    const String secondTechId = 'b2c3d4e5-2222-4333-8444-555566667777';
    server.registerUser(
      const MockUserAccount(
        technicianId: secondTechId,
        email: 'kythuat02@company.vn',
        password: 'MatKhauKhac123!',
        name: 'Trần Thị Bình',
      ),
    );

    final tech1Tokens = await login();
    final tech2Login = await _sendJsonRequest(
      client: client,
      method: 'POST',
      url: '${server.apiV1BaseUrl}/auth/login',
      jsonBody: <String, dynamic>{
        'email': 'kythuat02@company.vn',
        'password': 'MatKhauKhac123!',
      },
    );
    expect(tech2Login.statusCode, 200);
    final String tech2Token = tech2Login.body['access_token'] as String;

    // Tech 1 creates patrol
    final Map<String, dynamic> tech1Patrol = <String, dynamic>{
      'id': patrolId,
      'technician_id': techId,
      'technician_email': 'kythuat01@company.vn',
      'technician_name': 'Nguyễn Văn An',
      'route_code': 'TUYEN-01',
      'patrol_name': 'Phiên của Kỹ thuật viên 1',
      'status': 'in_progress',
      'gps_interval_sec': 10,
      'gps_distance_filter_m': 15.0,
      'started_at': '2026-11-29T07:00:00.000Z',
      'active_duration_sec': 0,
      'total_distance_m': 0.0,
      'current_segment_index': 0,
    };
    final createRes = await _sendJsonRequest(
      client: client,
      method: 'PUT',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId',
      headers: <String, String>{
        'Authorization': 'Bearer ${tech1Tokens.accessToken}',
      },
      jsonBody: tech1Patrol,
    );
    expect(createRes.statusCode, 201);

    // 1. Tech 2 attempts to create a new patrol claiming Tech 1's technician_id -> 403
    const String anotherPatrolId = '660e8400-e29b-41d4-a716-446655440001';
    final spoofCreate = await _sendJsonRequest(
      client: client,
      method: 'PUT',
      url: '${server.apiV1BaseUrl}/patrols/$anotherPatrolId',
      headers: <String, String>{'Authorization': 'Bearer $tech2Token'},
      jsonBody: <String, dynamic>{...tech1Patrol, 'id': anotherPatrolId},
    );
    expect(spoofCreate.statusCode, 403);
    expect((spoofCreate.body['error'] as Map)['code'], 'FORBIDDEN');

    // 2. Tech 2 attempts to mutate Tech 1's existing patrol using Tech 2's own technician_id -> 403
    final hijackExisting = await _sendJsonRequest(
      client: client,
      method: 'PUT',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId',
      headers: <String, String>{'Authorization': 'Bearer $tech2Token'},
      jsonBody: <String, dynamic>{
        ...tech1Patrol,
        'technician_id': secondTechId,
        'technician_email': 'kythuat02@company.vn',
        'technician_name': 'Trần Thị Bình',
        'status': 'paused',
      },
    );
    expect(hijackExisting.statusCode, 403);
    expect((hijackExisting.body['error'] as Map)['code'], 'FORBIDDEN');

    // 3. Tech 2 attempts POST /gps-batch on Tech 1's patrol -> 403
    final crossGps = await _sendJsonRequest(
      client: client,
      method: 'POST',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId/gps-batch',
      headers: <String, String>{'Authorization': 'Bearer $tech2Token'},
      jsonBody: <String, dynamic>{
        'patrol_id': patrolId,
        'points': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'c7b8d9e0-1234-4567-89ab-012345678901',
            'sequence_no': 1,
            'segment_index': 0,
            'latitude': 21.028511,
            'longitude': 105.804817,
            'accuracy': 4.8,
            'speed': 5.2,
            'timestamp': '2026-11-29T07:00:10.000Z',
          },
        ],
      },
    );
    expect(crossGps.statusCode, 403);
    expect((crossGps.body['error'] as Map)['code'], 'FORBIDDEN');

    // 4. Tech 2 attempts POST /photos on Tech 1's patrol -> 403
    final Uint8List validJpeg = Uint8List.fromList(
      <int>[0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4, 0xFF, 0xD9],
    );
    final crossPhoto = await _sendMultipartPhoto(
      client: client,
      url: '${server.apiV1BaseUrl}/patrols/$patrolId/photos',
      accessToken: tech2Token,
      photoId: photoId,
      imageBytes: validJpeg,
      metadata: <String, dynamic>{
        'id': photoId,
        'patrol_id': patrolId,
        'technician_id': secondTechId,
        'file_name': '$photoId.jpg',
        'file_size_bytes': validJpeg.length,
        'file_sha256': sha256.convert(validJpeg).toString(),
        'latitude': 21.029120,
        'longitude': 105.805310,
        'captured_at': '2026-11-29T07:22:15.000Z',
        'watermark_text': 'Vĩ độ: 21.029120 | Kinh độ: 105.805310',
      },
    );
    expect(crossPhoto.statusCode, 403);
    expect((crossPhoto.body['error'] as Map)['code'], 'FORBIDDEN');

    // Also Tech 1 uploading photo with Tech 2's technician_id in metadata -> 403
    final spoofPhotoMeta = await _sendMultipartPhoto(
      client: client,
      url: '${server.apiV1BaseUrl}/patrols/$patrolId/photos',
      accessToken: tech1Tokens.accessToken,
      photoId: photoId,
      imageBytes: validJpeg,
      metadata: <String, dynamic>{
        'id': photoId,
        'patrol_id': patrolId,
        'technician_id': secondTechId,
        'file_name': '$photoId.jpg',
        'file_size_bytes': validJpeg.length,
        'file_sha256': sha256.convert(validJpeg).toString(),
        'latitude': 21.029120,
        'longitude': 105.805310,
        'captured_at': '2026-11-29T07:22:15.000Z',
        'watermark_text': 'Vĩ độ: 21.029120 | Kinh độ: 105.805310',
      },
    );
    expect(spoofPhotoMeta.statusCode, 403);
    expect((spoofPhotoMeta.body['error'] as Map)['code'], 'FORBIDDEN');

    // 5. Tech 2 attempts POST /submit on Tech 1's patrol -> 403
    final crossSubmit = await _sendJsonRequest(
      client: client,
      method: 'POST',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId/submit',
      headers: <String, String>{'Authorization': 'Bearer $tech2Token'},
      jsonBody: <String, dynamic>{
        'id': 'f47ac10b-58cc-4372-a567-0e02b2c3d479',
        'patrol_id': patrolId,
        'technician_id': secondTechId,
        'gps_point_count': 0,
        'photo_count': 0,
      },
    );
    expect(crossSubmit.statusCode, 403);
    expect((crossSubmit.body['error'] as Map)['code'], 'FORBIDDEN');
  });

  test(
      'Truncated multipart/form-data to /photos immediately returns 400 INVALID_MULTIPART',
      () async {
    final tokens = await login();
    final createRes = await _sendJsonRequest(
      client: client,
      method: 'PUT',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId',
      headers: <String, String>{'Authorization': 'Bearer ${tokens.accessToken}'},
      jsonBody: <String, dynamic>{
        'id': patrolId,
        'technician_id': techId,
        'technician_email': 'kythuat01@company.vn',
        'technician_name': 'Nguyễn Văn An',
        'route_code': 'TUYEN-01',
        'patrol_name': 'Kiểm thử multipart bị cắt cụt',
        'status': 'in_progress',
        'gps_interval_sec': 10,
        'gps_distance_filter_m': 15.0,
        'started_at': '2026-11-29T07:00:00.000Z',
        'active_duration_sec': 0,
        'total_distance_m': 0.0,
        'current_segment_index': 0,
      },
    );
    expect(createRes.statusCode, 201);

    Future<({int statusCode, Map<String, dynamic> body})> sendRawMultipart(
      String boundary,
      List<int> rawBody,
    ) async {
      final HttpClientRequest req = await client.postUrl(
        Uri.parse('${server.apiV1BaseUrl}/patrols/$patrolId/photos'),
      );
      req.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer ${tokens.accessToken}',
      );
      req.headers.set(
        HttpHeaders.contentTypeHeader,
        'multipart/form-data; boundary=$boundary',
      );
      req.add(rawBody);
      final HttpClientResponse res =
          await req.close().timeout(const Duration(seconds: 2));
      final String text = await utf8.decoder
          .bind(res)
          .join()
          .timeout(const Duration(seconds: 2));
      return (
        statusCode: res.statusCode,
        body: jsonDecode(text) as Map<String, dynamic>,
      );
    }

    // 1. Truncated mid-part (no closing --trunc_b--)
    final List<int> truncatedMidPart = <int>[
      ...utf8.encode(
        '--trunc_b\r\n'
        'Content-Disposition: form-data; name="file"\r\n\r\n',
      ),
      0xFF,
      0xD8,
    ];
    final midPartRes = await sendRawMultipart('trunc_b', truncatedMidPart);
    expect(midPartRes.statusCode, 400);
    expect((midPartRes.body['error'] as Map)['code'], 'INVALID_MULTIPART');

    // 2. Truncated after first part inside second part
    final List<int> truncatedSecondPart = utf8.encode(
      '--trunc_b\r\n'
      'Content-Disposition: form-data; name="file"; filename="a.jpg"\r\n'
      'Content-Type: image/jpeg\r\n\r\n'
      'abc\r\n'
      '--trunc_b\r\n'
      'Content-Disposition: form-data; name="metadata"\r\n\r\n'
      '{"id":"$photoId"',
    );
    final secondPartRes =
        await sendRawMultipart('trunc_b', truncatedSecondPart);
    expect(secondPartRes.statusCode, 400);
    expect((secondPartRes.body['error'] as Map)['code'], 'INVALID_MULTIPART');

    // 3. Truncated unnamed part
    final List<int> truncatedUnnamed = utf8.encode(
      '--trunc_b\r\n'
      'Content-Disposition: form-data\r\n\r\n'
      'dangling_unnamed_bytes',
    );
    final unnamedTruncRes =
        await sendRawMultipart('trunc_b', truncatedUnnamed);
    expect(unnamedTruncRes.statusCode, 400);
    expect(
      (unnamedTruncRes.body['error'] as Map)['code'],
      'INVALID_MULTIPART',
    );

    // 4. Valid multipart containing an unnamed part alongside file + metadata drains cleanly
    final Uint8List validJpeg = Uint8List.fromList(
      <int>[0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4, 0xFF, 0xD9],
    );
    final Map<String, dynamic> validMeta = <String, dynamic>{
      'id': photoId,
      'patrol_id': patrolId,
      'technician_id': techId,
      'file_name': '$photoId.jpg',
      'file_size_bytes': validJpeg.length,
      'file_sha256': sha256.convert(validJpeg).toString(),
      'latitude': 21.029120,
      'longitude': 105.805310,
      'captured_at': '2026-11-29T07:22:15.000Z',
      'watermark_text': 'Vĩ độ: 21.029120 | Kinh độ: 105.805310',
    };
    final List<int> validWithUnnamed = <int>[
      ...utf8.encode(
        '--valid_b\r\n'
        'Content-Disposition: form-data\r\n\r\n'
        'ignored_unnamed_payload\r\n'
        '--valid_b\r\n'
        'Content-Disposition: form-data; name="file"; filename="$photoId.jpg"\r\n'
        'Content-Type: image/jpeg\r\n\r\n',
      ),
      ...validJpeg,
      ...utf8.encode(
        '\r\n--valid_b\r\n'
        'Content-Disposition: form-data; name="metadata"\r\n'
        'Content-Type: application/json; charset=utf-8\r\n\r\n'
        '${jsonEncode(validMeta)}\r\n'
        '--valid_b--\r\n',
      ),
    ];
    final validRes = await sendRawMultipart('valid_b', validWithUnnamed);
    expect(validRes.statusCode, 201);
    expect(validRes.body['status'], 'stored');
  });

  test('Malformed JSON or invalid UTF-8 to /auth/refresh returns 400 INVALID_JSON',
      () async {
    final List<List<int>> malformedBodies = <List<int>>[
      utf8.encode('[]'),
      utf8.encode('"hello"'),
      utf8.encode('42'),
      utf8.encode('true'),
      utf8.encode('null'),
      utf8.encode('{"broken": '),
      <int>[0xFF, 0xFE, 0xFD, 0x80], // invalid UTF-8
    ];

    for (final List<int> rawBody in malformedBodies) {
      final HttpClientRequest req = await client.postUrl(
        Uri.parse('${server.apiV1BaseUrl}/auth/refresh'),
      );
      req.headers.contentType = ContentType.json;
      req.add(rawBody);
      final HttpClientResponse res = await req.close();
      final String text = await utf8.decoder.bind(res).join();
      final Map<String, dynamic> body =
          jsonDecode(text) as Map<String, dynamic>;
      expect(res.statusCode, 400);
      expect((body['error'] as Map)['code'], 'INVALID_JSON');
      expect(body['request_id'], isA<String>());
    }
  });

  test(
      'Abrupt TCP close on chunked or Content-Length body returns 400 (never 500) and keeps server healthy',
      () async {
    final tokens = await login();
    final createRes = await _sendJsonRequest(
      client: client,
      method: 'PUT',
      url: '${server.apiV1BaseUrl}/patrols/$patrolId',
      headers: <String, String>{'Authorization': 'Bearer ${tokens.accessToken}'},
      jsonBody: <String, dynamic>{
        'id': patrolId,
        'technician_id': techId,
        'technician_email': 'kythuat01@company.vn',
        'technician_name': 'Nguyễn Văn An',
        'route_code': 'TUYEN-01',
        'patrol_name': 'Kiểm thử ngắt kết nối TCP đột ngột',
        'status': 'in_progress',
        'gps_interval_sec': 10,
        'gps_distance_filter_m': 15.0,
        'started_at': '2026-11-29T07:00:00.000Z',
        'active_duration_sec': 0,
        'total_distance_m': 0.0,
        'current_segment_index': 0,
      },
    );
    expect(createRes.statusCode, 201);

    Future<String> sendAbruptTcpRequest(String rawHttp) async {
      final Socket sock = await Socket.connect('127.0.0.1', server.port);
      try {
        sock.add(utf8.encode(rawHttp));
        await sock.flush();
        await sock.close();
        final BytesBuilder responseBytes = await sock
            .fold<BytesBuilder>(
              BytesBuilder(),
              (BytesBuilder builder, List<int> chunk) => builder..add(chunk),
            )
            .timeout(const Duration(seconds: 3));
        return latin1.decode(responseBytes.takeBytes());
      } finally {
        sock.destroy();
      }
    }

    // 1. Transfer-Encoding: chunked + partial chunk without 0\r\n\r\n
    final String chunkedAbruptRaw =
        'POST /api/v1/patrols/$patrolId/photos HTTP/1.1\r\n'
        'Host: 127.0.0.1:${server.port}\r\n'
        'Authorization: Bearer ${tokens.accessToken}\r\n'
        'Content-Type: multipart/form-data; boundary=raw_tcp_b\r\n'
        'Transfer-Encoding: chunked\r\n'
        'Connection: close\r\n'
        '\r\n'
        '4\r\n'
        '--ra\r\n';
    final String chunkedRes = await sendAbruptTcpRequest(chunkedAbruptRaw);
    expect(chunkedRes, startsWith('HTTP/1.1 400'));
    expect(chunkedRes, isNot(startsWith('HTTP/1.1 500')));

    // 2. Content-Length: 500 + partial multipart body
    final String contentLengthMultipartRaw =
        'POST /api/v1/patrols/$patrolId/photos HTTP/1.1\r\n'
        'Host: 127.0.0.1:${server.port}\r\n'
        'Authorization: Bearer ${tokens.accessToken}\r\n'
        'Content-Type: multipart/form-data; boundary=raw_tcp_b\r\n'
        'Content-Length: 500\r\n'
        'Connection: close\r\n'
        '\r\n'
        '--raw_tcp_b\r\n'
        'Content-Disposition: form-data; name="file"\r\n\r\n'
        'partial';
    final String contentLengthMultipartRes =
        await sendAbruptTcpRequest(contentLengthMultipartRaw);
    expect(contentLengthMultipartRes, startsWith('HTTP/1.1 400'));
    expect(contentLengthMultipartRes, isNot(startsWith('HTTP/1.1 500')));

    // 3. Content-Length: 500 + partial JSON body (non-multipart)
    final String contentLengthJsonRaw =
        'PUT /api/v1/patrols/$patrolId HTTP/1.1\r\n'
        'Host: 127.0.0.1:${server.port}\r\n'
        'Authorization: Bearer ${tokens.accessToken}\r\n'
        'Content-Type: application/json\r\n'
        'Content-Length: 500\r\n'
        'Connection: close\r\n'
        '\r\n'
        '{"id":"$patrolId"';
    final String contentLengthJsonRes =
        await sendAbruptTcpRequest(contentLengthJsonRaw);
    expect(contentLengthJsonRes, startsWith('HTTP/1.1 400'));
    expect(contentLengthJsonRes, isNot(startsWith('HTTP/1.1 500')));

    // 4. Server remains healthy afterward
    final healthAfter = await _sendJsonRequest(
      client: client,
      method: 'GET',
      url: '${server.baseUrl}/health',
    );
    expect(healthAfter.statusCode, 200);
    expect(healthAfter.body['status'], 'ok');
  });
}
