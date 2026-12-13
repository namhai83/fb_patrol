import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'models.dart';
import 'multipart_parser.dart';

class MockDirectServer {
  MockDirectServer({
    this.webhookSecret = 'whsec_sample_7f9a2b4c8d1e6f3a0b5c9d2e4f8a1b3c',
    this.maxGpsBatchBytes = 512 * 1024,
    this.maxPhotoBytes = 10 * 1024 * 1024,
    List<MockUserAccount>? users,
  }) {
    final List<MockUserAccount> initialUsers = users ??
        const <MockUserAccount>[
          MockUserAccount(
            technicianId: 'a1b2c3d4-1111-4222-8333-444455556666',
            email: 'kythuat01@company.vn',
            password: 'MatKhauBaoMat123!',
            name: 'Nguyễn Văn An',
          ),
        ];
    for (final MockUserAccount user in initialUsers) {
      _usersByEmail[user.email.toLowerCase()] = user;
    }
  }

  final String webhookSecret;
  int maxGpsBatchBytes;
  int maxPhotoBytes;
  bool maintenanceMode = false;
  bool forceNext500 = false;

  HttpServer? _server;
  int _requestCounter = 0;
  int _tokenCounter = 0;
  int _reportCounter = 0;

  final Map<String, MockUserAccount> _usersByEmail = <String, MockUserAccount>{};
  final Map<String, MockAuthSession> _sessionsByAccessToken =
      <String, MockAuthSession>{};
  final Map<String, MockAuthSession> _sessionsByRefreshToken =
      <String, MockAuthSession>{};

  final Map<String, Map<String, dynamic>> _patrolSessions =
      <String, Map<String, dynamic>>{};
  final Map<String, Map<String, Map<String, dynamic>>> _gpsPointsByPatrol =
      <String, Map<String, Map<String, dynamic>>>{};
  final Map<String, Map<String, StoredPhotoRecord>> _photosByPatrol =
      <String, Map<String, StoredPhotoRecord>>{};
  final Map<String, Map<String, dynamic>> _reportsByPatrol =
      <String, Map<String, dynamic>>{};
  final Set<String> _ingestedWebhookPatrolIds = <String>{};
  final List<ReceivedWebhookEvent> _receivedWebhooks =
      <ReceivedWebhookEvent>[];

  bool get isRunning => _server != null;

  int get port {
    final HttpServer? s = _server;
    if (s == null) {
      throw StateError('MockDirectServer has not been started.');
    }
    return s.port;
  }

  String get baseUrl => 'http://${_server!.address.address}:$port';

  String get apiV1BaseUrl => '$baseUrl/api/v1';

  Map<String, Map<String, dynamic>> get patrolSessions =>
      Map<String, Map<String, dynamic>>.unmodifiable(_patrolSessions);

  Map<String, Map<String, Map<String, dynamic>>> get gpsPointsByPatrol =>
      Map<String, Map<String, Map<String, dynamic>>>.unmodifiable(
        _gpsPointsByPatrol,
      );

  Map<String, Map<String, StoredPhotoRecord>> get photosByPatrol =>
      Map<String, Map<String, StoredPhotoRecord>>.unmodifiable(_photosByPatrol);

  Map<String, Map<String, dynamic>> get reportsByPatrol =>
      Map<String, Map<String, dynamic>>.unmodifiable(_reportsByPatrol);

  Set<String> get ingestedWebhookPatrolIds =>
      Set<String>.unmodifiable(_ingestedWebhookPatrolIds);

  List<ReceivedWebhookEvent> get receivedWebhooks =>
      List<ReceivedWebhookEvent>.unmodifiable(_receivedWebhooks);

  void registerUser(MockUserAccount account) {
    _usersByEmail[account.email.toLowerCase()] = account;
  }

  Future<void> start({
    String host = '127.0.0.1',
    int port = 0,
  }) async {
    if (_server != null) return;
    _server = await HttpServer.bind(host, port);
    _server!.listen(_handleHttpRequest);
  }

  Future<void> stop() async {
    final HttpServer? s = _server;
    _server = null;
    if (s != null) {
      await s.close(force: true);
    }
  }

  Future<void> _handleHttpRequest(HttpRequest request) async {
    final String reqId = 'req_${++_requestCounter}';
    try {
      final Uint8List bodyBytes;
      try {
        bodyBytes = await _readAllBytes(request);
      } on HttpException catch (e) {
        final String? contentType =
            request.headers.value(HttpHeaders.contentTypeHeader);
        final bool isMultipart = contentType != null &&
            contentType.toLowerCase().contains('multipart/form-data');
        await _sendError(
          request.response,
          statusCode: HttpStatus.badRequest,
          code: isMultipart ? 'INVALID_MULTIPART' : 'INCOMPLETE_REQUEST_BODY',
          message: isMultipart
              ? 'Dữ liệu multipart/form-data bị ngắt trước khi hoàn tất: ${e.message}'
              : 'Thân yêu cầu HTTP bị ngắt trước khi hoàn tất: ${e.message}',
          requestId: reqId,
        );
        return;
      }
      final String normalizedPath = _normalizePath(request.uri.path);
      final String method = request.method.toUpperCase();

      if (forceNext500) {
        forceNext500 = false;
        await _sendError(
          request.response,
          statusCode: HttpStatus.internalServerError,
          code: 'INTERNAL_SERVER_ERROR',
          message: 'Máy chủ nội bộ đang gặp sự cố tạm thời.',
          requestId: reqId,
        );
        return;
      }

      if (method == 'GET' && normalizedPath == '/health') {
        await _handleHealth(request, reqId);
        return;
      }

      if (method == 'POST' && normalizedPath == '/auth/login') {
        await _handleLogin(request, bodyBytes, reqId);
        return;
      }

      if (method == 'POST' && normalizedPath == '/auth/refresh') {
        await _handleRefresh(request, bodyBytes, reqId);
        return;
      }

      if (method == 'POST' &&
          (normalizedPath == '/webhook/patrol-completed' ||
              normalizedPath == '/webhooks/supabase/patrol-completed')) {
        await _handleWebhook(request, bodyBytes, reqId);
        return;
      }

      final MockAuthSession? authSession = _authenticate(request);
      if (authSession == null) {
        await _sendError(
          request.response,
          statusCode: HttpStatus.unauthorized,
          code: 'UNAUTHORIZED',
          message: 'Access Token không hợp lệ hoặc đã hết hạn.',
          requestId: reqId,
        );
        return;
      }

      final List<String> segments = normalizedPath
          .split('/')
          .where((String s) => s.isNotEmpty)
          .toList();

      if (segments.length == 2 &&
          segments[0] == 'patrols' &&
          method == 'PUT') {
        await _handleUpsertPatrol(
          request,
          authSession,
          segments[1],
          bodyBytes,
          reqId,
        );
        return;
      }

      if (segments.length == 3 &&
          segments[0] == 'patrols' &&
          segments[2] == 'gps-batch' &&
          method == 'POST') {
        await _handleGpsBatch(
          request,
          authSession,
          segments[1],
          bodyBytes,
          reqId,
        );
        return;
      }

      if (segments.length == 3 &&
          segments[0] == 'patrols' &&
          segments[2] == 'photos' &&
          method == 'POST') {
        await _handleUploadPhoto(
          request,
          authSession,
          segments[1],
          bodyBytes,
          reqId,
        );
        return;
      }

      if (segments.length == 3 &&
          segments[0] == 'patrols' &&
          segments[2] == 'submit' &&
          method == 'POST') {
        await _handleSubmitReport(
          request,
          authSession,
          segments[1],
          bodyBytes,
          reqId,
        );
        return;
      }

      await _sendError(
        request.response,
        statusCode: HttpStatus.notFound,
        code: 'NOT_FOUND',
        message: 'Không tìm thấy endpoint $method $normalizedPath.',
        requestId: reqId,
      );
    } catch (e) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.internalServerError,
        code: 'INTERNAL_SERVER_ERROR',
        message: 'Lỗi xử lý nội bộ trên mock server: $e',
        requestId: reqId,
      );
    }
  }

  String _normalizePath(String path) {
    if (path == '/api/v1') return '/';
    if (path.startsWith('/api/v1/')) {
      return path.substring('/api/v1'.length);
    }
    return path;
  }

  MockAuthSession? _authenticate(HttpRequest request) {
    final String? authHeader = request.headers.value(HttpHeaders.authorizationHeader);
    if (authHeader == null || !authHeader.startsWith('Bearer ')) {
      return null;
    }
    final String token = authHeader.substring('Bearer '.length).trim();
    final MockAuthSession? session = _sessionsByAccessToken[token];
    if (session == null) return null;
    if (DateTime.now().toUtc().isAfter(session.expiresAt)) {
      return null;
    }
    return session;
  }

  Future<void> _handleHealth(HttpRequest request, String reqId) async {
    if (maintenanceMode) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.serviceUnavailable,
        code: 'SERVICE_UNAVAILABLE',
        message: 'Máy chủ đang bảo trì hoặc tạm thời quá tải.',
        requestId: reqId,
      );
      return;
    }
    await _sendJson(
      request.response,
      HttpStatus.ok,
      <String, dynamic>{
        'status': 'ok',
        'service': 'fiberpatrol-internal-api',
        'version': '1.0.0',
        'server_time': _utcNowIso(),
      },
    );
  }

  Future<void> _handleLogin(
    HttpRequest request,
    Uint8List bodyBytes,
    String reqId,
  ) async {
    final Map<String, dynamic>? body = _decodeJsonObject(bodyBytes);
    if (body == null) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.badRequest,
        code: 'INVALID_JSON',
        message: 'Dữ liệu JSON không hợp lệ.',
        requestId: reqId,
      );
      return;
    }

    final Object? emailRaw = body['email'];
    final Object? passwordRaw = body['password'];
    if (emailRaw is! String ||
        passwordRaw is! String ||
        emailRaw.trim().isEmpty ||
        passwordRaw.isEmpty) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.badRequest,
        code: 'MISSING_CREDENTIALS',
        message: 'Thiếu email hoặc mật khẩu đăng nhập.',
        requestId: reqId,
      );
      return;
    }

    final MockUserAccount? user = _usersByEmail[emailRaw.trim().toLowerCase()];
    if (user == null || user.password != passwordRaw) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unauthorized,
        code: 'INVALID_CREDENTIALS',
        message: 'Email hoặc mật khẩu không chính xác.',
        requestId: reqId,
      );
      return;
    }

    final MockAuthSession session = _issueTokens(user);
    await _sendJson(
      request.response,
      HttpStatus.ok,
      <String, dynamic>{
        'access_token': session.accessToken,
        'refresh_token': session.refreshToken,
        'token_type': 'Bearer',
        'expires_at': session.expiresAt.toUtc().toIso8601String(),
        'technician': <String, dynamic>{
          'technician_id': user.technicianId,
          'technician_email': user.email,
          'technician_name': user.name,
        },
      },
    );
  }

  Future<void> _handleRefresh(
    HttpRequest request,
    Uint8List bodyBytes,
    String reqId,
  ) async {
    final Map<String, dynamic>? body = _decodeJsonObject(bodyBytes);
    if (body == null) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.badRequest,
        code: 'INVALID_JSON',
        message: 'Dữ liệu JSON không hợp lệ.',
        requestId: reqId,
      );
      return;
    }

    final String? refreshToken = _asNonEmptyString(body['refresh_token']);
    if (refreshToken == null) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unauthorized,
        code: 'INVALID_REFRESH_TOKEN',
        message: 'Refresh token không hợp lệ.',
        requestId: reqId,
      );
      return;
    }

    final MockAuthSession? existing =
        _sessionsByRefreshToken[refreshToken.trim()];
    if (existing == null) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unauthorized,
        code: 'REFRESH_TOKEN_EXPIRED',
        message: 'Phiên đăng nhập đã hết hạn hoặc bị thu hồi.',
        requestId: reqId,
      );
      return;
    }

    _sessionsByAccessToken.remove(existing.accessToken);
    _sessionsByRefreshToken.remove(existing.refreshToken);
    final MockAuthSession renewed = _issueTokens(existing.user);

    await _sendJson(
      request.response,
      HttpStatus.ok,
      <String, dynamic>{
        'access_token': renewed.accessToken,
        'refresh_token': renewed.refreshToken,
        'token_type': 'Bearer',
        'expires_at': renewed.expiresAt.toUtc().toIso8601String(),
      },
    );
  }

  MockAuthSession _issueTokens(MockUserAccount user) {
    final int seq = ++_tokenCounter;
    final String access = 'at_mock_${seq}_${user.technicianId}';
    final String refresh = 'rt_mock_${seq}_${user.technicianId}';
    final DateTime expiresAt = DateTime.now().toUtc().add(
          const Duration(hours: 8),
        );
    final MockAuthSession session = MockAuthSession(
      accessToken: access,
      refreshToken: refresh,
      expiresAt: expiresAt,
      user: user,
    );
    _sessionsByAccessToken[access] = session;
    _sessionsByRefreshToken[refresh] = session;
    return session;
  }

  Future<void> _handleUpsertPatrol(
    HttpRequest request,
    MockAuthSession authSession,
    String patrolId,
    Uint8List bodyBytes,
    String reqId,
  ) async {
    final Map<String, dynamic>? body = _decodeJsonObject(bodyBytes);
    if (body == null) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.badRequest,
        code: 'INVALID_JSON',
        message: 'Thân JSON phiên tuần tra không hợp lệ.',
        requestId: reqId,
      );
      return;
    }

    const List<String> requiredFields = <String>[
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
    for (final String field in requiredFields) {
      if (!body.containsKey(field) || body[field] == null) {
        await _sendError(
          request.response,
          statusCode: HttpStatus.badRequest,
          code: 'MISSING_FIELD',
          message: 'Thiếu trường bắt buộc: $field.',
          details: <String, dynamic>{'field': field},
          requestId: reqId,
        );
        return;
      }
    }

    final String? bodyId = _asNonEmptyString(body['id']);
    if (bodyId == null) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unprocessableEntity,
        code: 'INVALID_FIELD_TYPE',
        message: 'Trường id phải là chuỗi không rỗng.',
        details: const <String, dynamic>{'field': 'id'},
        requestId: reqId,
      );
      return;
    }
    if (bodyId != patrolId) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unprocessableEntity,
        code: 'PATROL_ID_MISMATCH',
        message: 'Trường id trong payload không khớp path {patrol_id}.',
        requestId: reqId,
      );
      return;
    }

    final String? technicianId = _asNonEmptyString(body['technician_id']);
    if (technicianId == null) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unprocessableEntity,
        code: 'INVALID_FIELD_TYPE',
        message: 'Trường technician_id phải là chuỗi không rỗng.',
        details: const <String, dynamic>{'field': 'technician_id'},
        requestId: reqId,
      );
      return;
    }
    if (technicianId != authSession.user.technicianId) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.forbidden,
        code: 'FORBIDDEN',
        message:
            'Không có quyền tạo hoặc cập nhật phiên tuần tra của kỹ thuật viên khác.',
        requestId: reqId,
      );
      return;
    }

    final Map<String, dynamic>? existing = _patrolSessions[patrolId];
    if (existing != null &&
        existing['technician_id'] != authSession.user.technicianId) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.forbidden,
        code: 'FORBIDDEN',
        message: 'Không có quyền truy cập phiên tuần tra của kỹ thuật viên khác.',
        requestId: reqId,
      );
      return;
    }

    final String? technicianEmail = _asNonEmptyString(body['technician_email']);
    final String? technicianName = _asNonEmptyString(body['technician_name']);
    final String? routeCode = _asNonEmptyString(body['route_code']);
    final String? patrolName = _asNonEmptyString(body['patrol_name']);
    final DateTime? startedAt = _asIsoDateTime(body['started_at']);
    final bool validInitialNote =
        body['initial_note'] == null || body['initial_note'] is String;
    final bool validRefRouteName = body['reference_route_name'] == null ||
        body['reference_route_name'] is String;
    final bool validPausedAt =
        body['paused_at'] == null || _asIsoDateTime(body['paused_at']) != null;
    final bool validEndedAt =
        body['ended_at'] == null || _asIsoDateTime(body['ended_at']) != null;

    if (technicianEmail == null ||
        technicianName == null ||
        routeCode == null ||
        patrolName == null ||
        startedAt == null ||
        !validInitialNote ||
        !validRefRouteName ||
        !validPausedAt ||
        !validEndedAt) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unprocessableEntity,
        code: 'INVALID_FIELD_TYPE',
        message: 'Kiểu dữ liệu hoặc định dạng thời gian trong payload không hợp lệ.',
        requestId: reqId,
      );
      return;
    }

    final String? status = _asNonEmptyString(body['status']);
    if (status != 'in_progress' && status != 'paused') {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unprocessableEntity,
        code: 'INVALID_STATUS',
        message:
            'PUT /patrols/{patrol_id} chỉ nhận trạng thái in_progress hoặc paused.',
        details: <String, dynamic>{'status': body['status']},
        requestId: reqId,
      );
      return;
    }

    final int? intervalSec = _asInt(body['gps_interval_sec']);
    final num? distanceFilter = _asFiniteNum(body['gps_distance_filter_m']);
    final int? activeDuration = _asInt(body['active_duration_sec']);
    final num? totalDistance = _asFiniteNum(body['total_distance_m']);
    final int? segmentIdx = _asInt(body['current_segment_index']);
    if (intervalSec == null ||
        intervalSec <= 0 ||
        distanceFilter == null ||
        distanceFilter < 0 ||
        activeDuration == null ||
        activeDuration < 0 ||
        totalDistance == null ||
        totalDistance < 0 ||
        segmentIdx == null ||
        segmentIdx < 0) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unprocessableEntity,
        code: 'INVALID_METRICS',
        message: 'Tham số thời gian, khoảng cách hoặc segment_index không hợp lệ.',
        requestId: reqId,
      );
      return;
    }

    if (existing != null && existing['status'] == 'completed') {
      await _sendError(
        request.response,
        statusCode: HttpStatus.conflict,
        code: 'PATROL_ALREADY_COMPLETED',
        message:
            'Phiên tuần tra này đã được chốt completed trên máy chủ, không thể hạ cấp.',
        requestId: reqId,
      );
      return;
    }

    final bool isNew = existing == null;
    _patrolSessions[patrolId] = Map<String, dynamic>.from(body);
    _gpsPointsByPatrol.putIfAbsent(
      patrolId,
      () => <String, Map<String, dynamic>>{},
    );
    _photosByPatrol.putIfAbsent(
      patrolId,
      () => <String, StoredPhotoRecord>{},
    );

    await _sendJson(
      request.response,
      isNew ? HttpStatus.created : HttpStatus.ok,
      <String, dynamic>{
        'patrol_id': patrolId,
        'status': status,
        'server_received_at': _utcNowIso(),
      },
    );
  }

  Future<void> _handleGpsBatch(
    HttpRequest request,
    MockAuthSession authSession,
    String patrolId,
    Uint8List bodyBytes,
    String reqId,
  ) async {
    if (bodyBytes.length > maxGpsBatchBytes) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.requestEntityTooLarge,
        code: 'PAYLOAD_TOO_LARGE',
        message: 'Lô GPS vượt quá kích thước cho phép của máy chủ.',
        details: <String, dynamic>{
          'max_bytes': maxGpsBatchBytes,
          'actual_bytes': bodyBytes.length,
        },
        requestId: reqId,
      );
      return;
    }

    final Map<String, dynamic>? session = _patrolSessions[patrolId];
    if (session == null) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.notFound,
        code: 'PATROL_NOT_FOUND',
        message: 'Không tìm thấy phiên tuần tra $patrolId.',
        requestId: reqId,
      );
      return;
    }
    if (session['technician_id'] != authSession.user.technicianId) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.forbidden,
        code: 'FORBIDDEN',
        message: 'Không có quyền đẩy tọa độ GPS cho phiên tuần tra của người khác.',
        requestId: reqId,
      );
      return;
    }
    if (session['status'] == 'completed') {
      await _sendError(
        request.response,
        statusCode: HttpStatus.conflict,
        code: 'PATROL_ALREADY_COMPLETED',
        message: 'Phiên tuần tra đã chốt completed, không thể thêm GPS.',
        requestId: reqId,
      );
      return;
    }

    final Map<String, dynamic>? body = _decodeJsonObject(bodyBytes);
    final Object? pointsRaw = body?['points'];
    if (body == null || pointsRaw is! List<dynamic>) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.badRequest,
        code: 'INVALID_JSON',
        message: 'Payload gps-batch thiếu danh sách points hợp lệ.',
        requestId: reqId,
      );
      return;
    }

    if (body.containsKey('technician_id') && body['technician_id'] != null) {
      final String? payloadTechId = _asNonEmptyString(body['technician_id']);
      if (payloadTechId == null) {
        await _sendError(
          request.response,
          statusCode: HttpStatus.unprocessableEntity,
          code: 'INVALID_FIELD_TYPE',
          message: 'Trường technician_id phải là chuỗi không rỗng.',
          requestId: reqId,
        );
        return;
      }
      if (payloadTechId != authSession.user.technicianId) {
        await _sendError(
          request.response,
          statusCode: HttpStatus.forbidden,
          code: 'FORBIDDEN',
          message: 'technician_id trong payload không khớp tài khoản đang đăng nhập.',
          requestId: reqId,
        );
        return;
      }
    }

    if (body['patrol_id'] != null && body['patrol_id'] != patrolId) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unprocessableEntity,
        code: 'PATROL_ID_MISMATCH',
        message: 'patrol_id trong body không khớp URL.',
        requestId: reqId,
      );
      return;
    }

    final List<({String id, Map<String, dynamic> data})> validatedPoints =
        <({String id, Map<String, dynamic> data})>[];

    for (final Object? item in pointsRaw) {
      if (item is! Map<String, dynamic>) {
        await _sendError(
          request.response,
          statusCode: HttpStatus.unprocessableEntity,
          code: 'INVALID_POINT',
          message: 'Phần tử GPS không đúng cấu trúc JSON.',
          requestId: reqId,
        );
        return;
      }

      final String? id = _asNonEmptyString(item['id']);
      final int? seq = _asInt(item['sequence_no']);
      final int? seg = _asInt(item['segment_index']);
      final num? lat = _asFiniteNum(item['latitude']);
      final num? lng = _asFiniteNum(item['longitude']);
      final Object? altRaw = item['altitude'];
      final bool validAlt = altRaw == null || _asFiniteNum(altRaw) != null;
      final num? accuracy = _asFiniteNum(item['accuracy']);
      final num? speed = _asFiniteNum(item['speed']);
      final DateTime? timestamp = _asIsoDateTime(item['timestamp']);

      if (id == null ||
          seq == null ||
          seq < 1 ||
          seg == null ||
          seg < 0 ||
          lat == null ||
          lat < -90.0 ||
          lat > 90.0 ||
          lng == null ||
          lng < -180.0 ||
          lng > 180.0 ||
          !validAlt ||
          accuracy == null ||
          accuracy < 0.0 ||
          speed == null ||
          speed < 0.0 ||
          timestamp == null) {
        await _sendError(
          request.response,
          statusCode: HttpStatus.unprocessableEntity,
          code: 'INVALID_WGS84_OR_POINT',
          message: 'Tọa độ GPS nằm ngoài miền WGS84 hoặc thiếu trường hợp lệ.',
          requestId: reqId,
        );
        return;
      }
      validatedPoints.add((id: id, data: Map<String, dynamic>.from(item)));
    }

    final Map<String, Map<String, dynamic>> store =
        _gpsPointsByPatrol.putIfAbsent(
      patrolId,
      () => <String, Map<String, dynamic>>{},
    );
    final List<String> acceptedIds = <String>[];
    final List<String> duplicateIds = <String>[];

    for (final ({String id, Map<String, dynamic> data}) pt in validatedPoints) {
      if (store.containsKey(pt.id)) {
        duplicateIds.add(pt.id);
      } else {
        store[pt.id] = pt.data;
        acceptedIds.add(pt.id);
      }
    }

    await _sendJson(
      request.response,
      HttpStatus.ok,
      <String, dynamic>{
        'patrol_id': patrolId,
        'accepted_ids': acceptedIds,
        'duplicate_ids': duplicateIds,
        'server_received_at': _utcNowIso(),
      },
    );
  }

  Future<void> _handleUploadPhoto(
    HttpRequest request,
    MockAuthSession authSession,
    String patrolId,
    Uint8List bodyBytes,
    String reqId,
  ) async {
    final Map<String, dynamic>? session = _patrolSessions[patrolId];
    if (session == null) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.notFound,
        code: 'PATROL_NOT_FOUND',
        message: 'Không tìm thấy phiên tuần tra $patrolId.',
        requestId: reqId,
      );
      return;
    }
    if (session['technician_id'] != authSession.user.technicianId) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.forbidden,
        code: 'FORBIDDEN',
        message: 'Không có quyền tải ảnh lên phiên tuần tra của người khác.',
        requestId: reqId,
      );
      return;
    }
    if (session['status'] == 'completed') {
      await _sendError(
        request.response,
        statusCode: HttpStatus.conflict,
        code: 'PATROL_ALREADY_COMPLETED',
        message: 'Phiên tuần tra đã chốt completed, không thể tải thêm ảnh.',
        requestId: reqId,
      );
      return;
    }

    final String? contentType =
        request.headers.value(HttpHeaders.contentTypeHeader);
    final String? boundary = extractMultipartBoundary(contentType);
    if (boundary == null) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.badRequest,
        code: 'INVALID_MULTIPART',
        message: 'Yêu cầu Content-Type multipart/form-data hợp lệ.',
        requestId: reqId,
      );
      return;
    }

    late final ParsedMultipartData form;
    try {
      form = await parseMultipartBody(
        bodyBytes: bodyBytes,
        boundary: boundary,
      );
    } catch (_) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.badRequest,
        code: 'INVALID_MULTIPART',
        message: 'Nội dung multipart/form-data không hợp lệ.',
        requestId: reqId,
      );
      return;
    }
    final ParsedMultipartPart? filePart = form.parts['file'];
    final ParsedMultipartPart? metadataPart = form.parts['metadata'];

    if (filePart == null || metadataPart == null) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.badRequest,
        code: 'MISSING_MULTIPART_PARTS',
        message: 'Thiếu phần file hoặc metadata trong multipart/form-data.',
        requestId: reqId,
      );
      return;
    }

    if (filePart.bytes.length > maxPhotoBytes) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.requestEntityTooLarge,
        code: 'PHOTO_TOO_LARGE',
        message:
            'Ảnh vượt quá dung lượng tối đa máy chủ cho phép. Không thể tải ảnh này lên.',
        details: <String, dynamic>{
          'max_bytes': maxPhotoBytes,
          'actual_bytes': filePart.bytes.length,
        },
        requestId: reqId,
      );
      return;
    }

    final Map<String, dynamic>? metadata = _decodeJsonObject(metadataPart.bytes);
    if (metadata == null) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.badRequest,
        code: 'INVALID_METADATA_JSON',
        message: 'Metadata ảnh không đúng định dạng JSON.',
        requestId: reqId,
      );
      return;
    }

    final String? photoId = _asNonEmptyString(metadata['id']);
    final String? metaPatrolId = _asNonEmptyString(metadata['patrol_id']);
    final String? techId = _asNonEmptyString(metadata['technician_id']);
    final String? fileName = _asNonEmptyString(metadata['file_name']);
    final int? declaredSize = _asInt(metadata['file_size_bytes']);
    final String? declaredSha = _asNonEmptyString(metadata['file_sha256']);
    final num? lat = _asFiniteNum(metadata['latitude']);
    final num? lng = _asFiniteNum(metadata['longitude']);
    final Object? altRaw = metadata['altitude'];
    final bool validAlt = altRaw == null || _asFiniteNum(altRaw) != null;
    final DateTime? capturedAt = _asIsoDateTime(metadata['captured_at']);
    final String? watermarkText = _asString(metadata['watermark_text']);
    final Object? exifRaw = metadata['exif_written'];
    final bool validExif = exifRaw == null || exifRaw is bool;
    final Object? noteRaw = metadata['note'];
    final bool validNote = noteRaw == null || noteRaw is String;

    if (techId != null && techId != authSession.user.technicianId) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.forbidden,
        code: 'FORBIDDEN',
        message: 'technician_id trong metadata ảnh không khớp tài khoản đăng nhập.',
        requestId: reqId,
      );
      return;
    }

    if (photoId == null ||
        metaPatrolId != patrolId ||
        techId == null ||
        fileName == null ||
        declaredSize == null ||
        declaredSize <= 0 ||
        declaredSha == null ||
        lat == null ||
        lat < -90.0 ||
        lat > 90.0 ||
        lng == null ||
        lng < -180.0 ||
        lng > 180.0 ||
        !validAlt ||
        capturedAt == null ||
        watermarkText == null ||
        !validExif ||
        !validNote) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unprocessableEntity,
        code: 'INVALID_PHOTO_METADATA',
        message: 'Metadata ảnh thiếu trường hoặc ngoài miền tọa độ WGS84.',
        requestId: reqId,
      );
      return;
    }

    if (filePart.bytes.isEmpty || filePart.bytes.length != declaredSize) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unprocessableEntity,
        code: 'FILE_SIZE_MISMATCH',
        message: 'Kích thước nhị phân ảnh không khớp file_size_bytes.',
        details: <String, dynamic>{
          'photo_id': photoId,
          'expected_size': declaredSize,
          'actual_size': filePart.bytes.length,
        },
        requestId: reqId,
      );
      return;
    }

    if (!_isValidJpegBytes(filePart.bytes)) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unprocessableEntity,
        code: 'INVALID_JPEG_FORMAT',
        message:
            'Tệp ảnh tải lên không đúng định dạng JPEG hợp lệ (thiếu SOI/EOI 0xFF 0xD8 ... 0xFF 0xD9).',
        details: <String, dynamic>{'photo_id': photoId},
        requestId: reqId,
      );
      return;
    }

    final String actualSha256 = sha256.convert(filePart.bytes).toString();
    final String expectedSha256 = declaredSha.toLowerCase();
    if (actualSha256 != expectedSha256) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unprocessableEntity,
        code: 'SHA256_MISMATCH',
        message:
            'Mã kiểm tra SHA-256 của ảnh tải lên không khớp với dữ liệu nhị phân.',
        details: <String, dynamic>{
          'photo_id': photoId,
          'expected_sha256': expectedSha256,
          'actual_sha256': actualSha256,
        },
        requestId: reqId,
      );
      return;
    }

    final Map<String, StoredPhotoRecord> photoStore =
        _photosByPatrol.putIfAbsent(
      patrolId,
      () => <String, StoredPhotoRecord>{},
    );
    final StoredPhotoRecord? existing = photoStore[photoId];
    if (existing != null) {
      await _sendJson(
        request.response,
        HttpStatus.ok,
        <String, dynamic>{
          'photo_id': existing.id,
          'patrol_id': patrolId,
          'remote_storage_path': existing.remoteStoragePath,
          'status': 'stored',
          'server_received_at': _utcNowIso(),
        },
      );
      return;
    }

    final DateTime capturedAtUtc = capturedAt.toUtc();
    final String yyyy = capturedAtUtc.year.toString().padLeft(4, '0');
    final String mm = capturedAtUtc.month.toString().padLeft(2, '0');
    final String dd = capturedAtUtc.day.toString().padLeft(2, '0');
    final String remotePath = '$yyyy/$mm/$dd/$patrolId/$photoId.jpg';

    photoStore[photoId] = StoredPhotoRecord(
      id: photoId,
      patrolId: patrolId,
      technicianId: techId,
      fileName: fileName,
      fileSizeBytes: filePart.bytes.length,
      fileSha256: actualSha256,
      remoteStoragePath: remotePath,
      bytes: filePart.bytes,
      metadata: Map<String, dynamic>.from(metadata),
    );

    await _sendJson(
      request.response,
      HttpStatus.created,
      <String, dynamic>{
        'photo_id': photoId,
        'patrol_id': patrolId,
        'remote_storage_path': remotePath,
        'status': 'stored',
        'server_received_at': _utcNowIso(),
      },
    );
  }

  Future<void> _handleSubmitReport(
    HttpRequest request,
    MockAuthSession authSession,
    String patrolId,
    Uint8List bodyBytes,
    String reqId,
  ) async {
    final Map<String, dynamic>? session = _patrolSessions[patrolId];
    if (session == null) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.notFound,
        code: 'PATROL_NOT_FOUND',
        message: 'Không tìm thấy phiên tuần tra $patrolId.',
        requestId: reqId,
      );
      return;
    }
    if (session['technician_id'] != authSession.user.technicianId) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.forbidden,
        code: 'FORBIDDEN',
        message: 'Không có quyền gửi báo cáo cho phiên tuần tra của người khác.',
        requestId: reqId,
      );
      return;
    }

    final Map<String, dynamic>? body = _decodeJsonObject(bodyBytes);
    if (body == null) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.badRequest,
        code: 'INVALID_JSON',
        message: 'Payload gửi báo cáo không đúng định dạng JSON.',
        requestId: reqId,
      );
      return;
    }

    if (body.containsKey('technician_id') && body['technician_id'] != null) {
      final String? payloadTechId = _asNonEmptyString(body['technician_id']);
      if (payloadTechId == null) {
        await _sendError(
          request.response,
          statusCode: HttpStatus.unprocessableEntity,
          code: 'INVALID_FIELD_TYPE',
          message: 'Trường technician_id phải là chuỗi không rỗng.',
          requestId: reqId,
        );
        return;
      }
      if (payloadTechId != authSession.user.technicianId) {
        await _sendError(
          request.response,
          statusCode: HttpStatus.forbidden,
          code: 'FORBIDDEN',
          message: 'technician_id trong báo cáo không khớp tài khoản đăng nhập.',
          requestId: reqId,
        );
        return;
      }
    }

    final String? reportId = _asNonEmptyString(body['id']);
    final String? bodyPatrolId = _asNonEmptyString(body['patrol_id']);
    final int? expectedGpsCount = _asInt(body['gps_point_count']);
    final int? expectedPhotoCount = _asInt(body['photo_count']);

    final Object? activeDurationRaw = body['active_duration_sec'];
    final bool validActiveDuration = activeDurationRaw == null ||
        (_asInt(activeDurationRaw) != null && _asInt(activeDurationRaw)! >= 0);
    final Object? totalDistanceRaw = body['total_distance_m'];
    final num? totalDistanceParsed = _asFiniteNum(totalDistanceRaw);
    final bool validTotalDistance = totalDistanceRaw == null ||
        (totalDistanceParsed != null && totalDistanceParsed >= 0);
    final bool validEndedAt =
        body['ended_at'] == null || _asIsoDateTime(body['ended_at']) != null;
    final bool validSubmittedAt = body['submitted_at'] == null ||
        _asIsoDateTime(body['submitted_at']) != null;
    final bool validStartedAt = body['started_at'] == null ||
        _asIsoDateTime(body['started_at']) != null;
    final bool validSummaryNote =
        body['summary_note'] == null || body['summary_note'] is String;
    final Object? photosRaw = body['photos'];
    final bool validPhotos = photosRaw == null ||
        (photosRaw is List<dynamic> &&
            photosRaw.every((Object? item) => item is Map<String, dynamic>));

    if (reportId == null ||
        bodyPatrolId != patrolId ||
        expectedGpsCount == null ||
        expectedGpsCount < 0 ||
        expectedPhotoCount == null ||
        expectedPhotoCount < 0 ||
        !validActiveDuration ||
        !validTotalDistance ||
        !validEndedAt ||
        !validSubmittedAt ||
        !validStartedAt ||
        !validSummaryNote ||
        !validPhotos) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.badRequest,
        code: 'INVALID_SUBMIT_PAYLOAD',
        message: 'Payload gửi báo cáo thiếu hoặc sai kiểu trường dữ liệu.',
        requestId: reqId,
      );
      return;
    }

    final Map<String, dynamic>? existingReport = _reportsByPatrol[patrolId];
    if (existingReport != null) {
      if (existingReport['id'] == reportId) {
        await _sendJson(
          request.response,
          HttpStatus.ok,
          <String, dynamic>{
            'patrol_id': patrolId,
            'report_id': reportId,
            'status': 'completed',
            'server_report_code': existingReport['server_report_code'],
            'ingested_at': existingReport['ingested_at'],
          },
        );
        return;
      } else {
        await _sendError(
          request.response,
          statusCode: HttpStatus.conflict,
          code: 'REPORT_ALREADY_SUBMITTED',
          message: 'Phiên tuần tra đã được gửi báo cáo trước đó với ID khác.',
          requestId: reqId,
        );
        return;
      }
    }

    final int actualGpsCount = _gpsPointsByPatrol[patrolId]?.length ?? 0;
    final int actualPhotoCount = _photosByPatrol[patrolId]?.length ?? 0;

    if (actualGpsCount != expectedGpsCount ||
        actualPhotoCount != expectedPhotoCount) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unprocessableEntity,
        code: 'COUNT_MISMATCH',
        message:
            'Số lượng tọa độ GPS hoặc ảnh chưa khớp dữ liệu đã tải lên máy chủ.',
        details: <String, dynamic>{
          'expected': <String, int>{
            'gps_point_count': expectedGpsCount,
            'photo_count': expectedPhotoCount,
          },
          'actual': <String, int>{
            'gps_point_count': actualGpsCount,
            'photo_count': actualPhotoCount,
          },
        },
        requestId: reqId,
      );
      return;
    }

    final DateTime now = DateTime.now().toUtc();
    final String yyyymmdd =
        '${now.year.toString().padLeft(4, '0')}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final String code =
        'BC-$yyyymmdd-${(++_reportCounter).toString().padLeft(4, '0')}';
    final String ingestedAt = now.toIso8601String();

    session['status'] = 'completed';
    session['ended_at'] = body['ended_at'];
    session['submitted_at'] = body['submitted_at'];
    session['summary_note'] = body['summary_note'];

    _reportsByPatrol[patrolId] = <String, dynamic>{
      ...body,
      'server_report_code': code,
      'ingested_at': ingestedAt,
    };

    await _sendJson(
      request.response,
      HttpStatus.ok,
      <String, dynamic>{
        'patrol_id': patrolId,
        'report_id': reportId,
        'status': 'completed',
        'server_report_code': code,
        'ingested_at': ingestedAt,
      },
    );
  }

  Future<void> _handleWebhook(
    HttpRequest request,
    Uint8List bodyBytes,
    String reqId,
  ) async {
    final String? signature = request.headers.value('x-webhook-signature');
    if (signature == null || signature.isEmpty) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unauthorized,
        code: 'MISSING_SIGNATURE',
        message: 'Thiếu header X-Webhook-Signature.',
        requestId: reqId,
      );
      return;
    }

    final Digest hmacDigest =
        Hmac(sha256, utf8.encode(webhookSecret)).convert(bodyBytes);
    final String expectedSignature = 'sha256=$hmacDigest';

    if (!_constantTimeEquals(signature, expectedSignature)) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unauthorized,
        code: 'INVALID_WEBHOOK_SIGNATURE',
        message: 'Chữ ký X-Webhook-Signature HMAC-SHA256 không hợp lệ.',
        requestId: reqId,
      );
      return;
    }

    final Map<String, dynamic>? payload = _decodeJsonObject(bodyBytes);
    if (payload == null) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.badRequest,
        code: 'INVALID_JSON',
        message: 'Payload webhook không đúng định dạng JSON.',
        requestId: reqId,
      );
      return;
    }

    final Object? webhookIdRaw = payload['webhook_id'];
    if (webhookIdRaw != null && webhookIdRaw is! String) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.badRequest,
        code: 'INVALID_WEBHOOK_PAYLOAD',
        message: 'Trường webhook_id phải là chuỗi nếu có mặt.',
        requestId: reqId,
      );
      return;
    }
    final String? webhookId = webhookIdRaw is String ? webhookIdRaw : null;

    final Object? recordObj = payload['record'];
    if (recordObj is! Map<String, dynamic>) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.badRequest,
        code: 'MISSING_RECORD',
        message: 'Payload webhook thiếu object record.',
        requestId: reqId,
      );
      return;
    }

    final Object? patrolIdObj = recordObj['id'];
    final Object? statusObj = recordObj['status'];
    if (patrolIdObj is! String ||
        patrolIdObj.isEmpty ||
        statusObj != 'completed') {
      await _sendError(
        request.response,
        statusCode: HttpStatus.badRequest,
        code: 'INVALID_PATROL_STATUS',
        message: 'Webhook chỉ xử lý bản ghi có status = completed.',
        requestId: reqId,
      );
      return;
    }

    if (_ingestedWebhookPatrolIds.contains(patrolIdObj)) {
      await _sendJson(
        request.response,
        HttpStatus.ok,
        <String, dynamic>{'status': 'already_ingested'},
      );
      return;
    }

    _ingestedWebhookPatrolIds.add(patrolIdObj);
    _receivedWebhooks.add(
      ReceivedWebhookEvent(
        patrolId: patrolIdObj,
        webhookId: webhookId,
        signatureHeader: signature,
        payload: payload,
        receivedAt: DateTime.now().toUtc(),
      ),
    );

    await _sendJson(
      request.response,
      HttpStatus.accepted,
      <String, dynamic>{
        'status': 'queued',
        'patrol_id': patrolIdObj,
      },
    );
  }

  static String? _asString(Object? value) => value is String ? value : null;

  static String? _asNonEmptyString(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    return value;
  }

  static int? _asInt(Object? value) => value is int ? value : null;

  static num? _asFiniteNum(Object? value) {
    if (value is! num) return null;
    return value.isFinite ? value : null;
  }

  static DateTime? _asIsoDateTime(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    return DateTime.tryParse(value);
  }

  static bool _isValidJpegBytes(Uint8List bytes) {
    return bytes.length >= 4 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[bytes.length - 2] == 0xFF &&
        bytes[bytes.length - 1] == 0xD9;
  }

  static bool _constantTimeEquals(String a, String b) {
    final List<int> bytesA = utf8.encode(a);
    final List<int> bytesB = utf8.encode(b);
    final int maxLen = bytesA.length > bytesB.length ? bytesA.length : bytesB.length;
    int diff = bytesA.length ^ bytesB.length;
    for (int i = 0; i < maxLen; i++) {
      final int ba = i < bytesA.length ? bytesA[i] : 0;
      final int bb = i < bytesB.length ? bytesB[i] : 0;
      diff |= ba ^ bb;
    }
    return diff == 0;
  }

  static Future<Uint8List> _readAllBytes(HttpRequest request) async {
    final BytesBuilder builder = BytesBuilder(copy: false);
    await for (final List<int> chunk in request) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  static Map<String, dynamic>? _decodeJsonObject(Uint8List bytes) {
    try {
      final Object? decoded = jsonDecode(utf8.decode(bytes));
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static String _utcNowIso() => DateTime.now().toUtc().toIso8601String();

  static Future<void> _sendJson(
    HttpResponse response,
    int statusCode,
    Map<String, dynamic> body,
  ) async {
    response.statusCode = statusCode;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(body));
    await response.close();
  }

  static Future<void> _sendError(
    HttpResponse response, {
    required int statusCode,
    required String code,
    required String message,
    required String requestId,
    Map<String, dynamic>? details,
  }) async {
    await _sendJson(
      response,
      statusCode,
      <String, dynamic>{
        'error': <String, dynamic>{
          'code': code,
          'message': message,
          'details': details ?? <String, dynamic>{},
        },
        'request_id': requestId,
        'timestamp': _utcNowIso(),
      },
    );
  }
}
