import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Tài khoản kỹ thuật viên mẫu dùng chung cho các loopback server E2E.
class LoopbackUserAccount {
  const LoopbackUserAccount({
    required this.technicianId,
    required this.email,
    required this.password,
    required this.name,
  });

  final String technicianId;
  final String email;
  final String password;
  final String name;

  static const LoopbackUserAccount defaultTech = LoopbackUserAccount(
    technicianId: 'a1b2c3d4-1111-4222-8333-444455556666',
    email: 'kythuat01@company.vn',
    password: 'MatKhauBaoMat123!',
    name: 'Nguyễn Văn An',
  );
}

/// Quy tắc tiêm lỗi HTTP có mục tiêu vào loopback server.
class LoopbackFaultRule {
  LoopbackFaultRule({
    this.method,
    this.pathContains,
    required this.statusCode,
    this.errorCode,
    this.message,
    this.remainingHits = 1,
  });

  final String? method;
  final String? pathContains;
  final int statusCode;
  final String? errorCode;
  final String? message;
  int remainingHits;

  bool matches(String reqMethod, String path) {
    if (remainingHits <= 0) {
      return false;
    }
    if (method != null && method!.toUpperCase() != reqMethod.toUpperCase()) {
      return false;
    }
    if (pathContains != null && !path.contains(pathContains!)) {
      return false;
    }
    return true;
  }
}

/// Bản ghi ảnh lưu trữ trên loopback server.
class LoopbackStoredPhoto {
  const LoopbackStoredPhoto({
    required this.id,
    required this.patrolId,
    required this.technicianId,
    required this.remoteStoragePath,
    required this.contentType,
    required this.bytes,
    required this.sha256Hex,
    this.metadata = const <String, Object?>{},
  });

  final String id;
  final String patrolId;
  final String technicianId;
  final String remoteStoragePath;
  final String contentType;
  final Uint8List bytes;
  final String sha256Hex;
  final Map<String, Object?> metadata;
}

/// Sự kiện webhook đã phát hoặc đã nhận qua `pg_net`.
class LoopbackWebhookRecord {
  const LoopbackWebhookRecord({
    required this.patrolId,
    required this.webhookId,
    required this.signatureHeader,
    required this.timestampHeader,
    required this.idempotencyKeyHeader,
    required this.payload,
    required this.rawBody,
    required this.recordedAt,
    this.responseStatusCode,
  });

  final String patrolId;
  final String? webhookId;
  final String signatureHeader;
  final String? timestampHeader;
  final String? idempotencyKeyHeader;
  final Map<String, Object?> payload;
  final Uint8List rawBody;
  final DateTime recordedAt;
  final int? responseStatusCode;
}

/// Bản ghi nhật ký HTTP đến loopback server phục vụ kiểm chứng thứ tự, header và payload.
class LoopbackHttpRequestLog {
  const LoopbackHttpRequestLog({
    required this.method,
    required this.path,
    required this.queryParameters,
    required this.headers,
    required this.bodyBytesLength,
    this.jsonBody,
  });

  final String method;
  final String path;
  final Map<String, String> queryParameters;
  final Map<String, String> headers;
  final int bodyBytesLength;
  final Object? jsonBody;
}

Map<String, String> _extractLowercaseHeaders(HttpHeaders headers) {
  final Map<String, String> out = <String, String>{};
  headers.forEach((String name, List<String> values) {
    out[name.toLowerCase()] = values.join(', ');
  });
  return Map<String, String>.unmodifiable(out);
}

Object? _tryDecodeJsonBodyIfApplicable(
  Map<String, String> headers,
  Uint8List bodyBytes,
) {
  if (bodyBytes.isEmpty) {
    return null;
  }
  final String contentType = headers['content-type'] ?? '';
  if (!contentType.toLowerCase().contains('application/json') &&
      !(bodyBytes.isNotEmpty &&
          (bodyBytes.first == 0x7B || bodyBytes.first == 0x5B))) {
    return null;
  }
  try {
    return jsonDecode(utf8.decode(bodyBytes));
  } catch (_) {
    return null;
  }
}

/// Một phần dữ liệu đã giải mã ở mức byte từ `multipart/form-data`.
class _ParsedMultipartPart {
  const _ParsedMultipartPart({
    required this.name,
    required this.filename,
    required this.contentType,
    required this.bytes,
  });

  final String? name;
  final String? filename;
  final String? contentType;
  final Uint8List bytes;
}

class _ParsedMultipartData {
  const _ParsedMultipartData(this.parts);

  final List<_ParsedMultipartPart> parts;

  _ParsedMultipartPart? findByName(String name) {
    for (final _ParsedMultipartPart part in parts) {
      if (part.name == name) {
        return part;
      }
    }
    return null;
  }

  /// Tìm phần tệp nhị phân: hỗ trợ cả `name="file"` (Direct REST)
  /// lẫn phần `name=""` của `storage_client` (`SupabaseClient.storage`).
  _ParsedMultipartPart? findFilePart() {
    final _ParsedMultipartPart? namedFile = findByName('file');
    if (namedFile != null) {
      return namedFile;
    }
    for (final _ParsedMultipartPart part in parts) {
      if (part.filename != null) {
        return part;
      }
    }
    for (final _ParsedMultipartPart part in parts) {
      if ((part.name == null || part.name!.isEmpty) &&
          part.contentType != null) {
        return part;
      }
    }
    for (final _ParsedMultipartPart part in parts) {
      if (part.name == null || part.name!.isEmpty) {
        return part;
      }
    }
    return null;
  }
}

String? _extractMultipartBoundary(String? contentTypeHeader) {
  if (contentTypeHeader == null) {
    return null;
  }
  if (!contentTypeHeader.toLowerCase().contains('multipart/form-data')) {
    return null;
  }
  final RegExp quoted = RegExp(r'boundary="([^"]+)"', caseSensitive: false);
  final RegExpMatch? qm = quoted.firstMatch(contentTypeHeader);
  if (qm != null) {
    return qm.group(1);
  }
  final RegExp unquoted =
      RegExp(r'boundary=([^\s;]+)', caseSensitive: false);
  final RegExpMatch? um = unquoted.firstMatch(contentTypeHeader);
  return um?.group(1);
}

int _indexOfBytes(Uint8List haystack, List<int> needle, [int start = 0]) {
  if (needle.isEmpty || start < 0 || start + needle.length > haystack.length) {
    return -1;
  }
  final int limit = haystack.length - needle.length;
  for (int i = start; i <= limit; i++) {
    bool match = true;
    for (int j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) {
        match = false;
        break;
      }
    }
    if (match) {
      return i;
    }
  }
  return -1;
}

/// Bộ phân tích `multipart/form-data` thuần `Uint8List` giữ nguyên từng byte JPEG
/// để không làm sai lệch mã SHA-256.
_ParsedMultipartData _parseMultipartBody({
  required Uint8List bodyBytes,
  required String boundary,
}) {
  final List<int> delimiter = ascii.encode('--$boundary');
  final List<int> crlf = <int>[0x0D, 0x0A];
  final List<int> headerEndMarker = <int>[0x0D, 0x0A, 0x0D, 0x0A];

  final List<_ParsedMultipartPart> parts = <_ParsedMultipartPart>[];
  int pos = _indexOfBytes(bodyBytes, delimiter, 0);
  if (pos < 0) {
    throw const FormatException('Missing multipart boundary');
  }

  while (pos >= 0) {
    int afterBoundary = pos + delimiter.length;
    if (afterBoundary + 2 <= bodyBytes.length &&
        bodyBytes[afterBoundary] == 0x2D &&
        bodyBytes[afterBoundary + 1] == 0x2D) {
      // Closing `--boundary--`
      break;
    }

    if (afterBoundary + 2 <= bodyBytes.length &&
        bodyBytes[afterBoundary] == 0x0D &&
        bodyBytes[afterBoundary + 1] == 0x0A) {
      afterBoundary += 2;
    } else if (afterBoundary < bodyBytes.length &&
        bodyBytes[afterBoundary] == 0x0A) {
      afterBoundary += 1;
    }

    final int nextBoundary = _indexOfBytes(bodyBytes, delimiter, afterBoundary);
    if (nextBoundary < 0) {
      break;
    }

    final int headerEnd =
        _indexOfBytes(bodyBytes, headerEndMarker, afterBoundary);
    if (headerEnd < 0 || headerEnd >= nextBoundary) {
      pos = nextBoundary;
      continue;
    }

    final String headersText =
        utf8.decode(bodyBytes.sublist(afterBoundary, headerEnd));
    int bodyEnd = nextBoundary;
    if (bodyEnd >= 2 &&
        bodyBytes[bodyEnd - 2] == crlf[0] &&
        bodyBytes[bodyEnd - 1] == crlf[1]) {
      bodyEnd -= 2;
    } else if (bodyEnd >= 1 && bodyBytes[bodyEnd - 1] == 0x0A) {
      bodyEnd -= 1;
    }

    final int bodyStart = headerEnd + headerEndMarker.length;
    final Uint8List partBytes = bodyStart <= bodyEnd
        ? Uint8List.fromList(bodyBytes.sublist(bodyStart, bodyEnd))
        : Uint8List(0);

    String? partName;
    String? filename;
    String? partContentType;

    for (final String line in headersText.split('\r\n')) {
      final int colonIdx = line.indexOf(':');
      if (colonIdx <= 0) {
        continue;
      }
      final String headerName = line.substring(0, colonIdx).trim().toLowerCase();
      final String headerVal = line.substring(colonIdx + 1).trim();
      if (headerName == 'content-disposition') {
        final RegExpMatch? nameMatch =
            RegExp(r'name="([^"]*)"').firstMatch(headerVal);
        if (nameMatch != null) {
          partName = nameMatch.group(1);
        }
        final RegExpMatch? fileMatch =
            RegExp(r'filename="([^"]*)"').firstMatch(headerVal);
        if (fileMatch != null) {
          filename = fileMatch.group(1);
        }
      } else if (headerName == 'content-type') {
        partContentType = headerVal;
      }
    }

    parts.add(
      _ParsedMultipartPart(
        name: partName,
        filename: filename,
        contentType: partContentType,
        bytes: partBytes,
      ),
    );
    pos = nextBoundary;
  }

  return _ParsedMultipartData(parts);
}

String _base64UrlNoPad(List<int> bytes) {
  return base64Url.encode(bytes).replaceAll('=', '');
}

Uint8List _decodeBase64UrlNoPad(String segment) {
  final int padLen = (4 - segment.length % 4) % 4;
  return base64Url.decode('$segment${'=' * padLen}');
}

String _mintJwt({
  required String sub,
  required String role,
  required String email,
  required String name,
  required String signingSecret,
  Duration ttl = const Duration(hours: 1),
}) {
  final int exp =
      DateTime.now().toUtc().add(ttl).millisecondsSinceEpoch ~/ 1000;
  final int iat = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
  final String header = _base64UrlNoPad(
    utf8.encode(jsonEncode(<String, String>{'alg': 'HS256', 'typ': 'JWT'})),
  );
  final String payload = _base64UrlNoPad(
    utf8.encode(
      jsonEncode(<String, Object?>{
        'sub': sub,
        'aud': 'authenticated',
        'role': role,
        'email': email,
        'iat': iat,
        'exp': exp,
        'user_metadata': <String, Object?>{
          'full_name': name,
          'technician_name': name,
        },
        'app_metadata': <String, Object?>{'provider': 'email'},
      }),
    ),
  );
  final String signingInput = '$header.$payload';
  final Digest sig =
      Hmac(sha256, utf8.encode(signingSecret)).convert(utf8.encode(signingInput));
  return '$signingInput.${_base64UrlNoPad(sig.bytes)}';
}

Map<String, Object?>? _decodeJwt(
  String token, {
  required String signingSecret,
  bool verifyExpiry = true,
}) {
  final List<String> segments = token.split('.');
  if (segments.length != 3) {
    return null;
  }
  try {
    final String signingInput = '${segments[0]}.${segments[1]}';
    final Digest expectedSig = Hmac(sha256, utf8.encode(signingSecret))
        .convert(utf8.encode(signingInput));
    final String expectedEncoded = _base64UrlNoPad(expectedSig.bytes);
    if (!_constantTimeEquals(segments[2], expectedEncoded)) {
      return null;
    }
    final Object? decoded = jsonDecode(
      utf8.decode(_decodeBase64UrlNoPad(segments[1])),
    );
    if (decoded is! Map<String, dynamic>) {
      return null;
    }
    if (verifyExpiry) {
      final Object? expObj = decoded['exp'];
      if (expObj is int) {
        final int nowSec = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
        if (nowSec >= expObj) {
          return null;
        }
      }
    }
    return Map<String, Object?>.from(decoded);
  } catch (_) {
    return null;
  }
}

bool _constantTimeEquals(String a, String b) {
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

Future<Uint8List> _readRequestBytes(HttpRequest request) async {
  final BytesBuilder builder = BytesBuilder(copy: false);
  await for (final List<int> chunk in request) {
    builder.add(chunk);
  }
  return builder.takeBytes();
}

Future<void> _writeJsonResponse(
  HttpResponse response,
  int statusCode,
  Object? body, {
  Map<String, String>? extraHeaders,
}) async {
  response.statusCode = statusCode;
  response.headers.contentType = ContentType.json;
  extraHeaders?.forEach(response.headers.set);
  if (body != null) {
    response.write(jsonEncode(body));
  }
  await response.close();
}

Future<void> _writeEmptyResponse(
  HttpResponse response,
  int statusCode, {
  Map<String, String>? extraHeaders,
}) async {
  response.statusCode = statusCode;
  extraHeaders?.forEach(response.headers.set);
  await response.close();
}

bool _isValidJpegBytes(Uint8List bytes) {
  return bytes.length >= 4 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[bytes.length - 2] == 0xFF &&
      bytes[bytes.length - 1] == 0xD9;
}

/// Loopback giả lập đầy đủ hạ tầng Supabase Staging:
/// Auth (`/auth/v1/*`), PostgREST (`/rest/v1/*`), RLS + immutability,
/// Storage (`/storage/v1/object/patrol-photos/*`), `pg_net` HMAC-SHA256 webhook
/// emitter và Edge Function `POST /functions/v1/cleanup-patrol`.
class SupabaseStagingLoopbackServer {
  SupabaseStagingLoopbackServer({
    this.anonKey = 'sb_test_anon_key',
    this.serviceRoleKey = 'sb_test_service_role_key',
    this.jwtSecret = 'sb_test_jwt_secret_key_for_e2e_loopback',
    this.webhookSecret = 'whsec_sample_7f9a2b4c8d1e6f3a0b5c9d2e4f8a1b3c',
    this.cleanupSecret = 'cln_sample_9c8b7a6d5e4f3a2b1c0d9e8f7a6b5c4d',
    this.webhookTargetUrl,
    this.maxStorageObjectBytes = 10 * 1024 * 1024,
    List<LoopbackUserAccount>? users,
  }) {
    final List<LoopbackUserAccount> seeded =
        users ?? const <LoopbackUserAccount>[LoopbackUserAccount.defaultTech];
    for (final LoopbackUserAccount user in seeded) {
      _usersByEmail[user.email.toLowerCase()] = user;
    }
  }

  final String anonKey;
  final String serviceRoleKey;
  final String jwtSecret;
  final String webhookSecret;
  final String cleanupSecret;
  String? webhookTargetUrl;
  int maxStorageObjectBytes;

  bool simulatePgNetFailure = false;
  bool simulateVaultSecretsMissing = false;
  bool forceStorageListError = false;
  bool forceStorageDeleteError = false;
  bool forceDbDeleteError = false;
  final List<LoopbackFaultRule> faultQueue = <LoopbackFaultRule>[];

  HttpServer? _server;
  StreamSubscription<HttpRequest>? _sub;
  final HttpClient _httpClient = HttpClient();
  final Set<Future<void>> _pendingWebhookTasks = <Future<void>>{};

  int _tokenSeq = 0;
  int _webhookSeq = 0;

  final Map<String, LoopbackUserAccount> _usersByEmail =
      <String, LoopbackUserAccount>{};
  final Map<String, LoopbackUserAccount> _usersByRefreshToken =
      <String, LoopbackUserAccount>{};
  final Set<String> _revokedAccessTokens = <String>{};

  final Map<String, Map<String, Object?>> _patrolSessions =
      <String, Map<String, Object?>>{};
  final Map<String, Map<String, Object?>> _gpsPoints =
      <String, Map<String, Object?>>{};
  final Map<String, Map<String, Object?>> _patrolPhotos =
      <String, Map<String, Object?>>{};
  final Map<String, Map<String, Object?>> _patrolReports =
      <String, Map<String, Object?>>{};
  final Map<String, LoopbackStoredPhoto> _storageObjects =
      <String, LoopbackStoredPhoto>{};
  final List<LoopbackWebhookRecord> _emittedWebhooks =
      <LoopbackWebhookRecord>[];
  final List<LoopbackHttpRequestLog> _requestLog =
      <LoopbackHttpRequestLog>[];

  bool get isRunning => _server != null;

  int get port {
    final HttpServer? s = _server;
    if (s == null) {
      throw StateError('SupabaseStagingLoopbackServer has not been started.');
    }
    return s.port;
  }

  String get baseUrl => 'http://${_server!.address.address}:$port';

  Map<String, Map<String, Object?>> get patrolSessions =>
      Map<String, Map<String, Object?>>.unmodifiable(_patrolSessions);

  Map<String, Map<String, Object?>> get gpsPoints =>
      Map<String, Map<String, Object?>>.unmodifiable(_gpsPoints);

  Map<String, Map<String, Object?>> get patrolPhotos =>
      Map<String, Map<String, Object?>>.unmodifiable(_patrolPhotos);

  Map<String, Map<String, Object?>> get patrolReports =>
      Map<String, Map<String, Object?>>.unmodifiable(_patrolReports);

  Map<String, LoopbackStoredPhoto> get storageObjects =>
      Map<String, LoopbackStoredPhoto>.unmodifiable(_storageObjects);

  List<LoopbackWebhookRecord> get emittedWebhooks =>
      List<LoopbackWebhookRecord>.unmodifiable(_emittedWebhooks);

  List<LoopbackHttpRequestLog> get requestLog =>
      List<LoopbackHttpRequestLog>.unmodifiable(_requestLog);

  void registerUser(LoopbackUserAccount account) {
    _usersByEmail[account.email.toLowerCase()] = account;
  }

  /// Cấp phát một cặp JWT hợp lệ dùng trực tiếp trong các bài test HTTP/adapter.
  String mintAuthenticatedToken(
    LoopbackUserAccount user, {
    Duration ttl = const Duration(hours: 1),
  }) {
    return _mintJwt(
      sub: user.technicianId,
      role: 'authenticated',
      email: user.email,
      name: user.name,
      signingSecret: jwtSecret,
      ttl: ttl,
    );
  }

  Future<void> start({String host = '127.0.0.1', int port = 0}) async {
    if (_server != null) {
      return;
    }
    _server = await HttpServer.bind(host, port);
    _sub = _server!.listen(_handleRequest);
  }

  Future<void> waitForWebhooks() async {
    while (_pendingWebhookTasks.isNotEmpty) {
      final List<Future<void>> batch = _pendingWebhookTasks.toList();
      await Future.wait(batch);
    }
  }

  Future<void> stop() async {
    await waitForWebhooks();
    final HttpServer? s = _server;
    _server = null;
    await _sub?.cancel();
    _sub = null;
    _httpClient.close(force: true);
    if (s != null) {
      await s.close(force: true);
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    try {
      final Uint8List bodyBytes = await _readRequestBytes(request);
      final String path = request.uri.path;
      final String method = request.method.toUpperCase();
      final Map<String, String> reqHeaders =
          _extractLowercaseHeaders(request.headers);
      _requestLog.add(
        LoopbackHttpRequestLog(
          method: method,
          path: path,
          queryParameters:
              Map<String, String>.unmodifiable(request.uri.queryParameters),
          headers: reqHeaders,
          bodyBytesLength: bodyBytes.length,
          jsonBody: _tryDecodeJsonBodyIfApplicable(reqHeaders, bodyBytes),
        ),
      );

      final LoopbackFaultRule? fault = _consumeMatchingFault(method, path);
      if (fault != null) {
        await _writeJsonResponse(
          request.response,
          fault.statusCode,
          <String, Object?>{
            'code': fault.errorCode ?? 'INJECTED_FAULT',
            'message': fault.message ?? 'Injected fault ${fault.statusCode}',
          },
        );
        return;
      }

      if (path.startsWith('/auth/v1/')) {
        await _handleAuth(request, method, path, bodyBytes);
        return;
      }

      if (path.startsWith('/rest/v1/')) {
        await _handlePostgrest(request, method, path, bodyBytes);
        return;
      }

      if (path.startsWith('/storage/v1/object/patrol-photos')) {
        await _handleStorage(request, method, path, bodyBytes);
        return;
      }

      if (path == '/functions/v1/cleanup-patrol') {
        await _handleCleanupFunction(request, method, bodyBytes);
        return;
      }

      await _writeJsonResponse(
        request.response,
        HttpStatus.notFound,
        <String, Object?>{'code': 'NOT_FOUND', 'message': 'Unknown route $path'},
      );
    } catch (e) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.internalServerError,
        <String, Object?>{
          'code': 'INTERNAL_ERROR',
          'message': e.toString(),
        },
      );
    }
  }

  LoopbackFaultRule? _consumeMatchingFault(String method, String path) {
    for (final LoopbackFaultRule rule in faultQueue) {
      if (rule.matches(method, path)) {
        rule.remainingHits -= 1;
        return rule;
      }
    }
    return null;
  }

  Future<void> _handleAuth(
    HttpRequest request,
    String method,
    String path,
    Uint8List bodyBytes,
  ) async {
    if (method == 'POST' && path == '/auth/v1/token') {
      final String grantType =
          request.uri.queryParameters['grant_type'] ?? 'password';
      final Object? decoded = _tryDecodeJson(bodyBytes);
      if (decoded is! Map<String, dynamic>) {
        await _writeJsonResponse(
          request.response,
          HttpStatus.badRequest,
          <String, Object?>{
            'error': 'invalid_request',
            'error_description': 'JSON body is required',
          },
        );
        return;
      }

      if (grantType == 'password') {
        final String email =
            (decoded['email'] as String? ?? '').trim().toLowerCase();
        final String password = decoded['password'] as String? ?? '';
        final LoopbackUserAccount? user = _usersByEmail[email];
        if (user == null || user.password != password) {
          await _writeJsonResponse(
            request.response,
            HttpStatus.badRequest,
            <String, Object?>{
              'error': 'invalid_grant',
              'error_description': 'Invalid login credentials',
            },
          );
          return;
        }
        await _sendGoTrueSession(request.response, user);
        return;
      }

      if (grantType == 'refresh_token') {
        final String rt = (decoded['refresh_token'] as String? ?? '').trim();
        final LoopbackUserAccount? user = _usersByRefreshToken.remove(rt);
        if (user == null) {
          await _writeJsonResponse(
            request.response,
            HttpStatus.unauthorized,
            <String, Object?>{
              'error': 'invalid_grant',
              'error_description': 'Invalid Refresh Token',
            },
          );
          return;
        }
        await _sendGoTrueSession(request.response, user);
        return;
      }

      await _writeJsonResponse(
        request.response,
        HttpStatus.badRequest,
        <String, Object?>{
          'error': 'unsupported_grant_type',
          'error_description': 'Unsupported grant_type $grantType',
        },
      );
      return;
    }

    if (method == 'POST' && path == '/auth/v1/logout') {
      final String? token = _extractBearerToken(request);
      if (token != null) {
        _revokedAccessTokens.add(token);
      }
      await _writeEmptyResponse(request.response, HttpStatus.noContent);
      return;
    }

    if (method == 'GET' && path == '/auth/v1/user') {
      final _CallerAuth? caller = _resolveCaller(request);
      if (caller == null || caller.isServiceRole || caller.userId == null) {
        await _writeJsonResponse(
          request.response,
          HttpStatus.unauthorized,
          <String, Object?>{'message': 'Invalid JWT'},
        );
        return;
      }
      final LoopbackUserAccount? user =
          _usersByEmail[(caller.email ?? '').toLowerCase()];
      await _writeJsonResponse(
        request.response,
        HttpStatus.ok,
        _buildGoTrueUserJson(
          id: caller.userId!,
          email: caller.email ?? user?.email ?? '',
          name: user?.name ?? '',
        ),
      );
      return;
    }

    await _writeJsonResponse(
      request.response,
      HttpStatus.notFound,
      <String, Object?>{'error': 'not_found'},
    );
  }

  Future<void> _sendGoTrueSession(
    HttpResponse response,
    LoopbackUserAccount user,
  ) async {
    const Duration ttl = Duration(hours: 1);
    final String accessToken = mintAuthenticatedToken(user, ttl: ttl);
    final String refreshToken = 'sb_rt_${++_tokenSeq}_${user.technicianId}';
    _usersByRefreshToken[refreshToken] = user;
    final int expiresAt =
        DateTime.now().toUtc().add(ttl).millisecondsSinceEpoch ~/ 1000;

    await _writeJsonResponse(
      response,
      HttpStatus.ok,
      <String, Object?>{
        'access_token': accessToken,
        'token_type': 'bearer',
        'expires_in': ttl.inSeconds,
        'expires_at': expiresAt,
        'refresh_token': refreshToken,
        'user': _buildGoTrueUserJson(
          id: user.technicianId,
          email: user.email,
          name: user.name,
        ),
      },
    );
  }

  Map<String, Object?> _buildGoTrueUserJson({
    required String id,
    required String email,
    required String name,
  }) {
    return <String, Object?>{
      'id': id,
      'aud': 'authenticated',
      'role': 'authenticated',
      'email': email,
      'app_metadata': <String, Object?>{'provider': 'email'},
      'user_metadata': <String, Object?>{
        'full_name': name,
        'technician_name': name,
      },
      'created_at': '2026-01-01T00:00:00.000Z',
    };
  }

  _CallerAuth? _resolveCaller(HttpRequest request) {
    final String? token = _extractBearerToken(request);
    final String? apiKey = request.headers.value('apikey');

    if (token != null) {
      if (_revokedAccessTokens.contains(token)) {
        return null;
      }
      if (token == serviceRoleKey) {
        return const _CallerAuth(isServiceRole: true);
      }
      final Map<String, Object?>? claims = _decodeJwt(
        token,
        signingSecret: jwtSecret,
      );
      if (claims == null) {
        return null;
      }
      final String role = claims['role'] as String? ?? 'authenticated';
      if (role == 'service_role') {
        return const _CallerAuth(isServiceRole: true);
      }
      final String? sub = claims['sub'] as String?;
      if (sub == null || sub.isEmpty) {
        return null;
      }
      return _CallerAuth(
        isServiceRole: false,
        userId: sub,
        email: claims['email'] as String?,
      );
    }

    if (apiKey == serviceRoleKey) {
      return const _CallerAuth(isServiceRole: true);
    }
    return null;
  }

  String? _extractBearerToken(HttpRequest request) {
    final String? auth =
        request.headers.value(HttpHeaders.authorizationHeader);
    if (auth == null || !auth.startsWith('Bearer ')) {
      return null;
    }
    return auth.substring('Bearer '.length).trim();
  }

  Future<void> _handlePostgrest(
    HttpRequest request,
    String method,
    String path,
    Uint8List bodyBytes,
  ) async {
    final _CallerAuth? caller = _resolveCaller(request);
    if (caller == null) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.unauthorized,
        <String, Object?>{'code': 'PGRST301', 'message': 'JWT expired or invalid'},
      );
      return;
    }

    final String table = path.substring('/rest/v1/'.length);
    final Map<String, Map<String, Object?>>? tableStore = switch (table) {
      'patrol_sessions' => _patrolSessions,
      'gps_points' => _gpsPoints,
      'patrol_photos' => _patrolPhotos,
      'patrol_reports' => _patrolReports,
      _ => null,
    };

    if (tableStore == null) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.notFound,
        <String, Object?>{'code': 'PGRST205', 'message': 'Unknown table $table'},
      );
      return;
    }

    final String prefer = request.headers.value('prefer') ?? '';
    final bool returnRepresentation = prefer.contains('return=representation');

    if (method == 'DELETE') {
      if (!caller.isServiceRole) {
        await _writeJsonResponse(
          request.response,
          HttpStatus.forbidden,
          <String, Object?>{
            'code': '42501',
            'message': 'new row violates row-level security policy (DELETE denied)',
          },
        );
        return;
      }
      final List<Map<String, Object?>> matched =
          _filterRows(tableStore.values, request.uri.queryParameters);
      final List<Map<String, Object?>> deleted = <Map<String, Object?>>[];
      for (final Map<String, Object?> row in matched) {
        final String id = row['id']! as String;
        tableStore.remove(id);
        deleted.add(row);
        if (table == 'patrol_sessions') {
          _gpsPoints.removeWhere(
            (String _, Map<String, Object?> r) => r['patrol_id'] == id,
          );
          _patrolPhotos.removeWhere(
            (String _, Map<String, Object?> r) => r['patrol_id'] == id,
          );
          _patrolReports.removeWhere(
            (String _, Map<String, Object?> r) => r['patrol_id'] == id,
          );
        }
      }
      if (returnRepresentation) {
        await _writeJsonResponse(request.response, HttpStatus.ok, deleted);
      } else {
        await _writeEmptyResponse(request.response, HttpStatus.noContent);
      }
      return;
    }

    if (method == 'GET') {
      final Iterable<Map<String, Object?>> scoped = caller.isServiceRole
          ? tableStore.values
          : tableStore.values.where(
              (Map<String, Object?> r) => r['technician_id'] == caller.userId,
            );
      final List<Map<String, Object?>> filtered =
          _filterRows(scoped, request.uri.queryParameters);
      _applySort(filtered, request.uri.queryParameters['order']);

      final int total = filtered.length;
      final ({int start, int end})? range = _parseRangeHeader(
        request.headers.value('range'),
        request.uri.queryParameters,
      );

      List<Map<String, Object?>> page = filtered;
      int statusCode = HttpStatus.ok;
      final Map<String, String> headers = <String, String>{};

      if (range != null) {
        if (total == 0 || range.start >= total) {
          page = <Map<String, Object?>>[];
          headers['content-range'] = '*/$total';
          statusCode = HttpStatus.ok;
        } else {
          final int actualEnd =
              range.end >= total ? total - 1 : range.end;
          page = filtered.sublist(range.start, actualEnd + 1);
          headers['content-range'] = '${range.start}-$actualEnd/$total';
          statusCode = page.length < total
              ? HttpStatus.partialContent
              : HttpStatus.ok;
        }
      } else if (prefer.contains('count=exact')) {
        headers['content-range'] =
            total == 0 ? '*/0' : '0-${total - 1}/$total';
      }

      if (prefer.contains('head=true')) {
        await _writeEmptyResponse(
          request.response,
          statusCode,
          extraHeaders: headers,
        );
      } else {
        await _writeJsonResponse(
          request.response,
          statusCode,
          page,
          extraHeaders: headers,
        );
      }
      return;
    }

    if (method == 'POST') {
      final Object? decoded = _tryDecodeJson(bodyBytes);
      final List<Map<String, Object?>> rows = <Map<String, Object?>>[];
      if (decoded is Map<String, dynamic>) {
        rows.add(Map<String, Object?>.from(decoded));
      } else if (decoded is List<dynamic>) {
        for (final Object? item in decoded) {
          if (item is! Map<String, dynamic>) {
            await _writeJsonResponse(
              request.response,
              HttpStatus.badRequest,
              <String, Object?>{'code': 'PGRST102', 'message': 'Invalid array item'},
            );
            return;
          }
          rows.add(Map<String, Object?>.from(item));
        }
      } else {
        await _writeJsonResponse(
          request.response,
          HttpStatus.badRequest,
          <String, Object?>{'code': 'PGRST102', 'message': 'Invalid JSON payload'},
        );
        return;
      }

      final String? onConflict = request.uri.queryParameters['on_conflict'];
      final bool mergeDuplicates = prefer.contains('resolution=merge-duplicates');
      final bool ignoreDuplicates =
          prefer.contains('resolution=ignore-duplicates');
      final bool upsertEnabled =
          onConflict != null || mergeDuplicates || ignoreDuplicates;

      final List<Map<String, Object?>> written = <Map<String, Object?>>[];

      for (final Map<String, Object?> rawRow in rows) {
        final Map<String, Object?> row = Map<String, Object?>.from(rawRow);
        final String? rlsError = _checkInsertRls(table, row, caller);
        if (rlsError != null) {
          await _writeJsonResponse(
            request.response,
            HttpStatus.forbidden,
            <String, Object?>{'code': '42501', 'message': rlsError},
          );
          return;
        }

        final String? checkErr = _validateStagingRow(table, row);
        if (checkErr != null) {
          await _writeJsonResponse(
            request.response,
            HttpStatus.badRequest,
            <String, Object?>{'code': '23514', 'message': checkErr},
          );
          return;
        }

        final String rowId = row['id']! as String;
        final String conflictField = onConflict ?? 'id';
        Map<String, Object?>? existing;
        if (conflictField == 'id') {
          existing = tableStore[rowId];
        } else {
          final Object? conflictVal = row[conflictField];
          for (final Map<String, Object?> candidate in tableStore.values) {
            if (candidate[conflictField] == conflictVal) {
              existing = candidate;
              break;
            }
          }
        }

        if (existing != null) {
          if (!upsertEnabled) {
            await _writeJsonResponse(
              request.response,
              HttpStatus.conflict,
              <String, Object?>{
                'code': '23505',
                'message': 'duplicate key value violates unique constraint',
              },
            );
            return;
          }
          if (ignoreDuplicates) {
            written.add(existing);
            continue;
          }
          if (!caller.isServiceRole &&
              existing['technician_id'] != caller.userId) {
            await _writeJsonResponse(
              request.response,
              HttpStatus.forbidden,
              <String, Object?>{
                'code': '42501',
                'message':
                    'RLS violation: cannot merge-upsert another technician row',
              },
            );
            return;
          }
          final String? existingStatus = existing['status'] as String?;
          if (table == 'patrol_sessions' &&
              !caller.isServiceRole &&
              existingStatus == 'completed') {
            await _writeJsonResponse(
              request.response,
              HttpStatus.forbidden,
              <String, Object?>{
                'code': '42501',
                'message':
                    'RLS prevents modifying completed patrol_sessions row',
              },
            );
            return;
          }
          final String existingId = existing['id']! as String;
          final Map<String, Object?> merged = <String, Object?>{
            ...existing,
            ...row,
            'id': existingId,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          };
          tableStore[existingId] = merged;
          if (table == 'patrol_sessions') {
            _maybeFirePatrolCompletedWebhook(existing, merged);
          }
          written.add(merged);
        } else {
          final String nowIso = DateTime.now().toUtc().toIso8601String();
          row.putIfAbsent('created_at', () => nowIso);
          if (table == 'patrol_sessions') {
            row.putIfAbsent('updated_at', () => nowIso);
          }
          tableStore[rowId] = row;
          written.add(row);
        }
      }

      if (returnRepresentation) {
        await _writeJsonResponse(request.response, HttpStatus.created, written);
      } else {
        await _writeEmptyResponse(request.response, HttpStatus.created);
      }
      return;
    }

    if (method == 'PATCH') {
      final Object? decoded = _tryDecodeJson(bodyBytes);
      if (decoded is! Map<String, dynamic>) {
        await _writeJsonResponse(
          request.response,
          HttpStatus.badRequest,
          <String, Object?>{'code': 'PGRST102', 'message': 'JSON object required'},
        );
        return;
      }
      final Map<String, Object?> patch = Map<String, Object?>.from(decoded);
      final List<Map<String, Object?>> matches =
          _filterRows(tableStore.values, request.uri.queryParameters);
      final List<Map<String, Object?>> updated = <Map<String, Object?>>[];

      for (final Map<String, Object?> existing in matches) {
        if (!caller.isServiceRole) {
          if (existing['technician_id'] != caller.userId) {
            await _writeJsonResponse(
              request.response,
              HttpStatus.forbidden,
              <String, Object?>{
                'code': '42501',
                'message': 'RLS violation: cannot update other technician row',
              },
            );
            return;
          }
          if (table == 'patrol_sessions' &&
              existing['status'] == 'completed') {
            await _writeJsonResponse(
              request.response,
              HttpStatus.forbidden,
              <String, Object?>{
                'code': '42501',
                'message':
                    'RLS policy tech_update_own_sessions blocks update once status=completed',
              },
            );
            return;
          }
        }

        final Map<String, Object?> nextRow = <String, Object?>{
          ...existing,
          ...patch,
          if (table == 'patrol_sessions')
            'updated_at': DateTime.now().toUtc().toIso8601String(),
        };
        final String? checkErr = _validateStagingRow(table, nextRow);
        if (checkErr != null) {
          await _writeJsonResponse(
            request.response,
            HttpStatus.badRequest,
            <String, Object?>{'code': '23514', 'message': checkErr},
          );
          return;
        }
        final String id = existing['id']! as String;
        tableStore[id] = nextRow;
        if (table == 'patrol_sessions') {
          _maybeFirePatrolCompletedWebhook(existing, nextRow);
        }
        updated.add(nextRow);
      }

      if (returnRepresentation) {
        await _writeJsonResponse(request.response, HttpStatus.ok, updated);
      } else {
        await _writeEmptyResponse(request.response, HttpStatus.noContent);
      }
      return;
    }

    await _writeJsonResponse(
      request.response,
      HttpStatus.methodNotAllowed,
      <String, Object?>{'message': 'Method $method not supported'},
    );
  }

  String? _checkInsertRls(
    String table,
    Map<String, Object?> row,
    _CallerAuth caller,
  ) {
    if (caller.isServiceRole) {
      return null;
    }
    if (row['technician_id'] != caller.userId) {
      return 'RLS violation: technician_id must match auth.uid()';
    }
    if (table != 'patrol_sessions') {
      final Object? patrolId = row['patrol_id'];
      final Map<String, Object?>? parent =
          patrolId is String ? _patrolSessions[patrolId] : null;
      if (parent == null || parent['technician_id'] != caller.userId) {
        return 'RLS violation: parent patrol_sessions must belong to auth.uid()';
      }
    }
    return null;
  }

  String? _validateStagingRow(String table, Map<String, Object?> row) {
    if (row['id'] is! String || (row['id']! as String).isEmpty) {
      return 'id must be a non-empty uuid string';
    }
    switch (table) {
      case 'patrol_sessions':
        final Object? status = row['status'];
        if (status != 'in_progress' &&
            status != 'paused' &&
            status != 'completed') {
          return 'status check violation: $status';
        }
        final num? interval = row['gps_interval_sec'] as num?;
        if (interval != null && interval <= 0) {
          return 'gps_interval_sec must be > 0';
        }
        final num? distFilter = row['gps_distance_filter_m'] as num?;
        if (distFilter != null && distFilter < 0) {
          return 'gps_distance_filter_m must be >= 0';
        }
        return null;
      case 'gps_points':
        final num? seq = row['sequence_no'] as num?;
        final num? seg = row['segment_index'] as num?;
        final num? lat = row['latitude'] as num?;
        final num? lng = row['longitude'] as num?;
        final num? acc = row['accuracy'] as num?;
        final num? spd = row['speed'] as num?;
        if (seq == null || seq < 1) {
          return 'sequence_no must be >= 1';
        }
        if (seg != null && seg < 0) {
          return 'segment_index must be >= 0';
        }
        if (lat == null || lat < -90.0 || lat > 90.0) {
          return 'latitude out of WGS84 bounds';
        }
        if (lng == null || lng < -180.0 || lng > 180.0) {
          return 'longitude out of WGS84 bounds';
        }
        if (acc != null && acc < 0) {
          return 'accuracy must be >= 0';
        }
        if (spd != null && spd < 0) {
          return 'speed must be >= 0';
        }
        return null;
      case 'patrol_photos':
        final num? size = row['file_size_bytes'] as num?;
        final String? sha = row['file_sha256'] as String?;
        final num? lat = row['latitude'] as num?;
        final num? lng = row['longitude'] as num?;
        if (size == null || size <= 0) {
          return 'file_size_bytes must be > 0';
        }
        if (sha == null || sha.length != 64) {
          return 'file_sha256 must be 64 characters';
        }
        if (lat == null || lat < -90.0 || lat > 90.0) {
          return 'latitude out of WGS84 bounds';
        }
        if (lng == null || lng < -180.0 || lng > 180.0) {
          return 'longitude out of WGS84 bounds';
        }
        return null;
      case 'patrol_reports':
        final Object? patrolId = row['patrol_id'];
        if (patrolId is! String || patrolId.isEmpty) {
          return 'patrol_id is required';
        }
        return null;
      default:
        return null;
    }
  }

  List<Map<String, Object?>> _filterRows(
    Iterable<Map<String, Object?>> rows,
    Map<String, String> queryParams,
  ) {
    final List<Map<String, Object?>> out = <Map<String, Object?>>[];
    for (final Map<String, Object?> row in rows) {
      bool matches = true;
      for (final MapEntry<String, String> entry in queryParams.entries) {
        final String key = entry.key;
        final String val = entry.value;
        if (key == 'select' || key == 'order' || key == 'limit' || key == 'offset') {
          continue;
        }
        if (val.startsWith('eq.')) {
          final String expected = val.substring(3);
          if ('${row[key]}' != expected) {
            matches = false;
            break;
          }
        } else if (val.startsWith('lt.')) {
          final String boundStr = val.substring(3);
          final Object? rowVal = row[key];
          if (rowVal is! String) {
            matches = false;
            break;
          }
          final DateTime? rowDt = DateTime.tryParse(rowVal);
          final DateTime? boundDt = DateTime.tryParse(boundStr);
          if (rowDt != null && boundDt != null) {
            if (!rowDt.toUtc().isBefore(boundDt.toUtc())) {
              matches = false;
              break;
            }
          } else if (rowVal.compareTo(boundStr) >= 0) {
            matches = false;
            break;
          }
        }
      }
      if (matches) {
        out.add(row);
      }
    }
    return out;
  }

  void _applySort(List<Map<String, Object?>> rows, String? orderParam) {
    if (orderParam == null || orderParam.trim().isEmpty) {
      return;
    }
    final List<String> parts = orderParam.split('.');
    final String column = parts[0];
    final bool desc = parts.length > 1 && parts[1].toLowerCase() == 'desc';
    rows.sort((Map<String, Object?> a, Map<String, Object?> b) {
      final Object? va = a[column];
      final Object? vb = b[column];
      int cmp;
      if (va is num && vb is num) {
        cmp = va.compareTo(vb);
      } else {
        cmp = '${va ?? ''}'.compareTo('${vb ?? ''}');
      }
      return desc ? -cmp : cmp;
    });
  }

  ({int start, int end})? _parseRangeHeader(
    String? rangeHeader,
    Map<String, String> queryParams,
  ) {
    if (rangeHeader != null && rangeHeader.contains('-')) {
      final String raw = rangeHeader.replaceFirst('items=', '').trim();
      final List<String> parts = raw.split('-');
      if (parts.length == 2) {
        final int? start = int.tryParse(parts[0].trim());
        final int? end = int.tryParse(parts[1].trim());
        if (start != null && end != null && start >= 0 && end >= start) {
          return (start: start, end: end);
        }
      }
    }
    final int? offset = int.tryParse(queryParams['offset'] ?? '');
    final int? limit = int.tryParse(queryParams['limit'] ?? '');
    final int effectiveOffset = offset ?? 0;
    if (limit != null && effectiveOffset >= 0 && limit > 0) {
      return (start: effectiveOffset, end: effectiveOffset + limit - 1);
    }
    return null;
  }

  void _maybeFirePatrolCompletedWebhook(
    Map<String, Object?> oldRecord,
    Map<String, Object?> newRecord,
  ) {
    if (oldRecord['status'] == 'completed' ||
        newRecord['status'] != 'completed') {
      return;
    }
    if (simulateVaultSecretsMissing ||
        simulatePgNetFailure ||
        webhookTargetUrl == null ||
        webhookTargetUrl!.trim().isEmpty) {
      // Mô phỏng `EXCEPTION WHEN OTHERS` trong trigger pg_net:
      // status='completed' KHÔNG bị rollback; Cron Sweep 15 phút sẽ thu hồi.
      return;
    }

    final String patrolId = newRecord['id']! as String;
    final String webhookId = 'wh_${++_webhookSeq}_${patrolId.replaceAll('-', '')}';
    final String sentAt = DateTime.now().toUtc().toIso8601String();
    final Map<String, Object?> payload = <String, Object?>{
      'event_type': 'patrol.completed',
      'webhook_id': webhookId,
      'sent_at': sentAt,
      'schema': 'public',
      'table': 'patrol_sessions',
      'type': 'UPDATE',
      'record': Map<String, Object?>.from(newRecord),
      'old_record': <String, Object?>{
        'id': oldRecord['id'],
        'status': oldRecord['status'],
      },
    };
    final Uint8List rawBody = Uint8List.fromList(utf8.encode(jsonEncode(payload)));
    final Digest sig =
        Hmac(sha256, utf8.encode(webhookSecret)).convert(rawBody);
    final String signatureHeader = 'sha256=$sig';
    final String timestampHeader = sentAt;
    final String target = webhookTargetUrl!;

    late final Future<void> task;
    task = () async {
      int? statusCode;
      try {
        final HttpClientRequest req = await _httpClient
            .postUrl(Uri.parse(target))
            .timeout(const Duration(seconds: 10));
        req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
        req.headers.set('X-Webhook-Signature', signatureHeader);
        req.headers.set('X-Webhook-Timestamp', timestampHeader);
        req.headers.set('X-Idempotency-Key', patrolId);
        req.add(rawBody);
        final HttpClientResponse res = await req.close();
        statusCode = res.statusCode;
        await res.drain<void>();
      } catch (_) {
        // EXCEPTION WHEN OTHERS: không làm rollback giao dịch completed.
      } finally {
        _emittedWebhooks.add(
          LoopbackWebhookRecord(
            patrolId: patrolId,
            webhookId: webhookId,
            signatureHeader: signatureHeader,
            timestampHeader: timestampHeader,
            idempotencyKeyHeader: patrolId,
            payload: payload,
            rawBody: rawBody,
            recordedAt: DateTime.now().toUtc(),
            responseStatusCode: statusCode,
          ),
        );
      }
    }();
    _pendingWebhookTasks.add(task);
    unawaited(
      task.whenComplete(() => _pendingWebhookTasks.remove(task)),
    );
  }

  Future<void> _handleStorage(
    HttpRequest request,
    String method,
    String path,
    Uint8List bodyBytes,
  ) async {
    final _CallerAuth? caller = _resolveCaller(request);
    if (caller == null) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.unauthorized,
        <String, Object?>{'error': 'Unauthorized'},
      );
      return;
    }

    const String prefix = '/storage/v1/object/patrol-photos';
    final String remainder = path.length > prefix.length
        ? path.substring(prefix.length)
        : '';
    final String objectPath =
        remainder.startsWith('/') ? remainder.substring(1) : remainder;

    if (method == 'POST' || method == 'PUT') {
      if (objectPath.isEmpty) {
        await _writeJsonResponse(
          request.response,
          HttpStatus.badRequest,
          <String, Object?>{'error': 'Missing object path'},
        );
        return;
      }
      final List<String> segments =
          objectPath.split('/').where((String s) => s.isNotEmpty).toList();
      if (!caller.isServiceRole &&
          (segments.isEmpty || segments[0] != caller.userId)) {
        await _writeJsonResponse(
          request.response,
          HttpStatus.forbidden,
          <String, Object?>{
            'statusCode': '403',
            'error': 'Unauthorized',
            'message': 'RLS forbids uploading outside auth.uid() folder',
          },
        );
        return;
      }

      Uint8List fileBytes = bodyBytes;
      String? fileContentType =
          request.headers.value(HttpHeaders.contentTypeHeader);
      final String? boundary = _extractMultipartBoundary(fileContentType);
      if (boundary != null) {
        try {
          final _ParsedMultipartData form = _parseMultipartBody(
            bodyBytes: bodyBytes,
            boundary: boundary,
          );
          final _ParsedMultipartPart? filePart = form.findFilePart();
          if (filePart == null) {
            await _writeJsonResponse(
              request.response,
              HttpStatus.badRequest,
              <String, Object?>{'error': 'Missing file part in multipart'},
            );
            return;
          }
          fileBytes = filePart.bytes;
          fileContentType = filePart.contentType ?? fileContentType;
        } catch (_) {
          await _writeJsonResponse(
            request.response,
            HttpStatus.badRequest,
            <String, Object?>{'error': 'Invalid multipart payload'},
          );
          return;
        }
      }

      final String normalizedMime =
          (fileContentType ?? '').split(';').first.trim().toLowerCase();
      if (normalizedMime != 'image/jpeg' && normalizedMime != 'image/jpg') {
        await _writeJsonResponse(
          request.response,
          HttpStatus.unsupportedMediaType,
          <String, Object?>{
            'statusCode': '415',
            'error': 'InvalidMimeType',
            'message': 'Only image/jpeg is allowed in patrol-photos bucket',
          },
        );
        return;
      }

      if (fileBytes.length > maxStorageObjectBytes) {
        await _writeJsonResponse(
          request.response,
          HttpStatus.requestEntityTooLarge,
          <String, Object?>{
            'statusCode': '413',
            'error': 'EntityTooLarge',
            'message': 'File exceeds 10MB bucket limit',
          },
        );
        return;
      }

      final bool upsert =
          (request.headers.value('x-upsert') ?? '').toLowerCase() == 'true';
      if (!upsert && _storageObjects.containsKey(objectPath)) {
        await _writeJsonResponse(
          request.response,
          HttpStatus.conflict,
          <String, Object?>{
            'statusCode': '409',
            'error': 'Duplicate',
            'message': 'The resource already exists',
          },
        );
        return;
      }

      final String techId = segments.isNotEmpty ? segments[0] : '';
      final String patrolId = segments.length > 1 ? segments[1] : '';
      final String fileName = segments.isNotEmpty ? segments.last : objectPath;
      final String photoId = fileName.endsWith('.jpg')
          ? fileName.substring(0, fileName.length - 4)
          : fileName;

      _storageObjects[objectPath] = LoopbackStoredPhoto(
        id: photoId,
        patrolId: patrolId,
        technicianId: techId,
        remoteStoragePath: objectPath,
        contentType: 'image/jpeg',
        bytes: fileBytes,
        sha256Hex: sha256.convert(fileBytes).toString(),
      );

      await _writeJsonResponse(
        request.response,
        HttpStatus.ok,
        <String, Object?>{
          'Key': 'patrol-photos/$objectPath',
          'Id': objectPath,
        },
      );
      return;
    }

    if (method == 'GET') {
      final LoopbackStoredPhoto? stored = _storageObjects[objectPath];
      if (stored == null) {
        await _writeJsonResponse(
          request.response,
          HttpStatus.notFound,
          <String, Object?>{'error': 'not_found'},
        );
        return;
      }
      if (!caller.isServiceRole && stored.technicianId != caller.userId) {
        await _writeJsonResponse(
          request.response,
          HttpStatus.forbidden,
          <String, Object?>{'error': 'Forbidden'},
        );
        return;
      }
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType('image', 'jpeg');
      request.response.add(stored.bytes);
      await request.response.close();
      return;
    }

    if (method == 'DELETE') {
      if (!caller.isServiceRole) {
        await _writeJsonResponse(
          request.response,
          HttpStatus.forbidden,
          <String, Object?>{
            'statusCode': '403',
            'error': 'Unauthorized',
            'message': 'authenticated role has zero DELETE policies on storage',
          },
        );
        return;
      }

      final List<Map<String, Object?>> removed = <Map<String, Object?>>[];
      if (objectPath.isNotEmpty) {
        final LoopbackStoredPhoto? obj = _storageObjects.remove(objectPath);
        if (obj != null) {
          removed.add(<String, Object?>{'name': objectPath, 'id': obj.id});
        }
      } else {
        final Object? decoded = _tryDecodeJson(bodyBytes);
        if (decoded is Map<String, dynamic> &&
            decoded['prefixes'] is List<dynamic>) {
          for (final Object? prefixObj in decoded['prefixes'] as List<dynamic>) {
            if (prefixObj is String) {
              final LoopbackStoredPhoto? obj = _storageObjects.remove(prefixObj);
              if (obj != null) {
                removed.add(<String, Object?>{'name': prefixObj, 'id': obj.id});
              }
            }
          }
        }
      }
      await _writeJsonResponse(request.response, HttpStatus.ok, removed);
      return;
    }

    await _writeJsonResponse(
      request.response,
      HttpStatus.methodNotAllowed,
      <String, Object?>{'error': 'Method $method not allowed'},
    );
  }

  Future<void> _handleCleanupFunction(
    HttpRequest request,
    String method,
    Uint8List bodyBytes,
  ) async {
    if (method != 'POST') {
      await _writeJsonResponse(
        request.response,
        HttpStatus.methodNotAllowed,
        <String, Object?>{
          'success': false,
          'error_code': 'METHOD_NOT_ALLOWED',
          'message': 'Chỉ hỗ trợ phương thức POST.',
        },
      );
      return;
    }

    final String authHeader =
        request.headers.value(HttpHeaders.authorizationHeader) ?? '';
    final String expectedAuth = 'Bearer $serviceRoleKey';
    final String receivedSecret =
        request.headers.value('x-cleanup-secret') ?? '';

    if (authHeader.isEmpty ||
        !_constantTimeEquals(authHeader, expectedAuth) ||
        receivedSecret.isEmpty ||
        !_constantTimeEquals(receivedSecret, cleanupSecret)) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.unauthorized,
        <String, Object?>{
          'success': false,
          'error_code': 'UNAUTHORIZED',
          'message': 'Xác thực service_role hoặc X-Cleanup-Secret không hợp lệ.',
        },
      );
      return;
    }

    final Object? decoded = _tryDecodeJson(bodyBytes);
    if (decoded is! Map<String, dynamic>) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.badRequest,
        <String, Object?>{
          'success': false,
          'error_code': 'INVALID_JSON',
          'message': 'Thân request JSON không hợp lệ.',
        },
      );
      return;
    }

    final Object? patrolIdRaw = decoded['patrol_id'];
    final Object? verifiedGpsRaw = decoded['verified_gps_count'];
    final Object? verifiedPhotoRaw = decoded['verified_photo_count'];

    if (patrolIdRaw is! String ||
        patrolIdRaw.trim().isEmpty ||
        verifiedGpsRaw is! num ||
        verifiedPhotoRaw is! num) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.badRequest,
        <String, Object?>{
          'success': false,
          'error_code': 'BAD_REQUEST',
          'message':
              'Thiếu patrol_id, verified_gps_count hoặc verified_photo_count.',
        },
      );
      return;
    }

    final String patrolId = patrolIdRaw.trim();
    final Map<String, Object?>? session = _patrolSessions[patrolId];
    if (session == null) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.notFound,
        <String, Object?>{
          'success': false,
          'error_code': 'PATROL_NOT_FOUND',
          'message':
              'Không tìm thấy phiên tuần tra $patrolId trên Supabase Staging.',
        },
      );
      return;
    }

    if (session['status'] != 'completed') {
      await _writeJsonResponse(
        request.response,
        HttpStatus.conflict,
        <String, Object?>{
          'success': false,
          'error_code': 'PATROL_NOT_COMPLETED',
          'message':
              "Phiên tuần tra đang ở trạng thái '${session['status']}', chưa thể xóa dữ liệu đệm.",
        },
      );
      return;
    }

    final Object? payloadTechId = decoded['technician_id'];
    if (payloadTechId is String &&
        payloadTechId.isNotEmpty &&
        payloadTechId != session['technician_id']) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.conflict,
        <String, Object?>{
          'success': false,
          'error_code': 'TECHNICIAN_MISMATCH',
          'message':
              'technician_id không khớp với phiên tuần tra trên Staging.',
        },
      );
      return;
    }

    final int stagingGpsCount = _gpsPoints.values
        .where((Map<String, Object?> r) => r['patrol_id'] == patrolId)
        .length;
    final List<Map<String, Object?>> photoRows = _patrolPhotos.values
        .where((Map<String, Object?> r) => r['patrol_id'] == patrolId)
        .toList();
    final int stagingPhotoCount = photoRows.length;
    final int stagingReportCount = _patrolReports.values
        .where((Map<String, Object?> r) => r['patrol_id'] == patrolId)
        .length;

    if (stagingGpsCount != verifiedGpsRaw.toInt() ||
        stagingPhotoCount != verifiedPhotoRaw.toInt()) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.conflict,
        <String, Object?>{
          'success': false,
          'error_code': 'COUNT_MISMATCH',
          'message':
              'Số lượng bản ghi trên Supabase Staging không khớp với số lượng Server nội bộ xác nhận; hủy thao tác xóa.',
          'staging_counts': <String, int>{
            'gps': stagingGpsCount,
            'photos': stagingPhotoCount,
          },
          'verified_counts': <String, int>{
            'gps': verifiedGpsRaw.toInt(),
            'photos': verifiedPhotoRaw.toInt(),
          },
        },
      );
      return;
    }

    if (forceStorageListError) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.badGateway,
        <String, Object?>{
          'success': false,
          'error_code': 'STORAGE_LIST_FAILED',
          'message': 'Không thể liệt kê tệp Storage trước khi xóa.',
        },
      );
      return;
    }

    final Set<String> pathsToDelete = <String>{};
    for (final Map<String, Object?> row in photoRows) {
      final Object? remote = row['remote_storage_path'];
      if (remote is String && remote.trim().isNotEmpty) {
        pathsToDelete.add(remote.trim());
      }
    }
    final String folderPrefix = '${session['technician_id']}/$patrolId/';
    for (final String key in _storageObjects.keys) {
      if (key.startsWith(folderPrefix)) {
        pathsToDelete.add(key);
      }
    }

    int deletedStorageObjects = 0;
    if (pathsToDelete.isNotEmpty) {
      if (forceStorageDeleteError) {
        await _writeJsonResponse(
          request.response,
          HttpStatus.badGateway,
          <String, Object?>{
            'success': false,
            'error_code': 'STORAGE_DELETE_FAILED',
            'message':
                'Xóa Storage thất bại; đã hủy xóa PostgreSQL để tránh orphan objects.',
          },
        );
        return;
      }
      for (final String objPath in pathsToDelete) {
        if (_storageObjects.remove(objPath) != null) {
          deletedStorageObjects += 1;
        }
      }
    }

    if (forceDbDeleteError) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.badGateway,
        <String, Object?>{
          'success': false,
          'error_code': 'DB_DELETE_FAILED',
          'message': 'Đã xóa Storage nhưng xóa PostgreSQL thất bại.',
        },
      );
      return;
    }

    _patrolSessions.remove(patrolId);
    _gpsPoints.removeWhere(
      (String _, Map<String, Object?> r) => r['patrol_id'] == patrolId,
    );
    _patrolPhotos.removeWhere(
      (String _, Map<String, Object?> r) => r['patrol_id'] == patrolId,
    );
    _patrolReports.removeWhere(
      (String _, Map<String, Object?> r) => r['patrol_id'] == patrolId,
    );

    await _writeJsonResponse(
      request.response,
      HttpStatus.ok,
      <String, Object?>{
        'success': true,
        'patrol_id': patrolId,
        'server_report_code': decoded['server_report_code'],
        'deleted_storage_objects': deletedStorageObjects,
        'deleted_gps_count': stagingGpsCount,
        'deleted_photo_count': stagingPhotoCount,
        'deleted_report_count': stagingReportCount,
        'cleaned_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  static Object? _tryDecodeJson(Uint8List bytes) {
    try {
      return jsonDecode(utf8.decode(bytes));
    } catch (_) {
      return null;
    }
  }
}

class _CallerAuth {
  const _CallerAuth({
    required this.isServiceRole,
    this.userId,
    this.email,
  });

  final bool isServiceRole;
  final String? userId;
  final String? email;
}

/// Server nội bộ tiếp nhận Webhook từ Supabase `pg_net`, kéo dữ liệu phân trang
/// (`Range: 0-999`), xác thực SHA-256 ảnh Storage, lưu báo cáo nội bộ,
/// gọi `cleanup-patrol` và chạy Cron Sweep 15 phút thu hồi phiên trễ hạn.
class InternalIngestLoopbackServer {
  InternalIngestLoopbackServer({
    required this.stagingServer,
    this.webhookSecret = 'whsec_sample_7f9a2b4c8d1e6f3a0b5c9d2e4f8a1b3c',
    this.autoProcessWebhooks = true,
  });

  final SupabaseStagingLoopbackServer stagingServer;
  final String webhookSecret;
  bool autoProcessWebhooks;

  HttpServer? _server;
  StreamSubscription<HttpRequest>? _sub;
  final HttpClient _httpClient = HttpClient();
  final Set<Future<void>> _pendingTasks = <Future<void>>{};

  int _reportCounter = 0;
  final Set<String> _ingestedPatrolIds = <String>{};
  final Map<String, Map<String, Object?>> _ingestedReports =
      <String, Map<String, Object?>>{};
  final List<LoopbackWebhookRecord> _receivedWebhooks =
      <LoopbackWebhookRecord>[];
  final List<String> _ingestErrors = <String>[];

  bool get isRunning => _server != null;

  int get port {
    final HttpServer? s = _server;
    if (s == null) {
      throw StateError('InternalIngestLoopbackServer has not been started.');
    }
    return s.port;
  }

  String get baseUrl => 'http://${_server!.address.address}:$port';

  String get webhookUrl =>
      '$baseUrl/api/v1/webhooks/supabase/patrol-completed';

  Set<String> get ingestedPatrolIds =>
      Set<String>.unmodifiable(_ingestedPatrolIds);

  Map<String, Map<String, Object?>> get ingestedReports =>
      Map<String, Map<String, Object?>>.unmodifiable(_ingestedReports);

  List<LoopbackWebhookRecord> get receivedWebhooks =>
      List<LoopbackWebhookRecord>.unmodifiable(_receivedWebhooks);

  List<String> get ingestErrors => List<String>.unmodifiable(_ingestErrors);

  Future<void> start({String host = '127.0.0.1', int port = 0}) async {
    if (_server != null) {
      return;
    }
    _server = await HttpServer.bind(host, port);
    _sub = _server!.listen(_handleRequest);
  }

  Future<void> waitForIdle() async {
    await stagingServer.waitForWebhooks();
    while (_pendingTasks.isNotEmpty) {
      final List<Future<void>> batch = _pendingTasks.toList();
      await Future.wait(batch);
    }
  }

  Future<void> stop() async {
    await waitForIdle();
    final HttpServer? s = _server;
    _server = null;
    await _sub?.cancel();
    _sub = null;
    _httpClient.close(force: true);
    if (s != null) {
      await s.close(force: true);
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    try {
      final Uint8List bodyBytes = await _readRequestBytes(request);
      final String path = request.uri.path;
      final String method = request.method.toUpperCase();

      if (method == 'POST' &&
          (path == '/api/v1/webhooks/supabase/patrol-completed' ||
              path == '/webhook/patrol-completed' ||
              path == '/webhooks/supabase/patrol-completed')) {
        await _handleWebhook(request, bodyBytes);
        return;
      }

      await _writeJsonResponse(
        request.response,
        HttpStatus.notFound,
        <String, Object?>{'code': 'NOT_FOUND', 'message': 'Unknown path $path'},
      );
    } catch (e) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.internalServerError,
        <String, Object?>{'code': 'INTERNAL_ERROR', 'message': e.toString()},
      );
    }
  }

  Future<void> _handleWebhook(
    HttpRequest request,
    Uint8List bodyBytes,
  ) async {
    final String? signature = request.headers.value('x-webhook-signature');
    if (signature == null || signature.isEmpty) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.unauthorized,
        <String, Object?>{
          'error': <String, Object?>{
            'code': 'MISSING_SIGNATURE',
            'message': 'Thiếu header X-Webhook-Signature.',
          },
        },
      );
      return;
    }

    final Digest hmac =
        Hmac(sha256, utf8.encode(webhookSecret)).convert(bodyBytes);
    final String expectedSignature = 'sha256=$hmac';
    if (!_constantTimeEquals(signature, expectedSignature)) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.unauthorized,
        <String, Object?>{
          'error': <String, Object?>{
            'code': 'INVALID_WEBHOOK_SIGNATURE',
            'message': 'Chữ ký X-Webhook-Signature HMAC-SHA256 không hợp lệ.',
          },
        },
      );
      return;
    }

    final Object? decoded = _tryDecodeJson(bodyBytes);
    if (decoded is! Map<String, dynamic>) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.badRequest,
        <String, Object?>{'code': 'INVALID_JSON'},
      );
      return;
    }
    final Map<String, Object?> payload = Map<String, Object?>.from(decoded);
    final Object? recordRaw = payload['record'];
    if (recordRaw is! Map<String, dynamic>) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.badRequest,
        <String, Object?>{'code': 'MISSING_RECORD'},
      );
      return;
    }

    final String? patrolId = recordRaw['id'] as String?;
    final String? status = recordRaw['status'] as String?;
    if (patrolId == null || patrolId.isEmpty || status != 'completed') {
      await _writeJsonResponse(
        request.response,
        HttpStatus.badRequest,
        <String, Object?>{'code': 'INVALID_PATROL_STATUS'},
      );
      return;
    }

    if (_ingestedPatrolIds.contains(patrolId)) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.ok,
        <String, Object?>{'status': 'already_ingested'},
      );
      return;
    }

    _receivedWebhooks.add(
      LoopbackWebhookRecord(
        patrolId: patrolId,
        webhookId: payload['webhook_id'] as String?,
        signatureHeader: signature,
        timestampHeader: request.headers.value('x-webhook-timestamp'),
        idempotencyKeyHeader: request.headers.value('x-idempotency-key'),
        payload: payload,
        rawBody: bodyBytes,
        recordedAt: DateTime.now().toUtc(),
      ),
    );

    await _writeJsonResponse(
      request.response,
      HttpStatus.accepted,
      <String, Object?>{'status': 'queued', 'patrol_id': patrolId},
    );

    if (autoProcessWebhooks) {
      late final Future<void> task;
      task = () async {
        try {
          await ingestAndCleanupPatrol(patrolId);
        } catch (e) {
          _ingestErrors.add('$patrolId: $e');
        }
      }();
      _pendingTasks.add(task);
      unawaited(task.whenComplete(() => _pendingTasks.remove(task)));
    }
  }

  /// Kéo toàn bộ dữ liệu phiên tuần tra từ Supabase Staging (phân trang `Range: 0-999`),
  /// tải & kiểm tra `bytes.length` + `SHA-256` ảnh Storage, lưu báo cáo nội bộ
  /// và gọi `POST /functions/v1/cleanup-patrol`.
  Future<Map<String, Object?>> ingestAndCleanupPatrol(
    String patrolId, {
    bool runCleanup = true,
  }) async {
    final List<Map<String, Object?>> sessions = await _getStagingJsonList(
      '/rest/v1/patrol_sessions?id=eq.$patrolId&select=*',
    );
    if (sessions.isEmpty) {
      throw StateError('Staging patrol_sessions missing for $patrolId');
    }
    final Map<String, Object?> session = sessions.first;

    final List<Map<String, Object?>> reports = await _getStagingJsonList(
      '/rest/v1/patrol_reports?patrol_id=eq.$patrolId&select=*',
    );

    // Pull gps_points với phân trang Range: 0-999, 1000-1999...
    final List<Map<String, Object?>> gpsPoints = <Map<String, Object?>>[];
    int start = 0;
    const int pageSize = 1000;
    while (true) {
      final int end = start + pageSize - 1;
      final ({
        List<Map<String, Object?>> rows,
        int? totalCount,
      }) page = await _getStagingPagedList(
        '/rest/v1/gps_points?patrol_id=eq.$patrolId&order=sequence_no.asc',
        rangeHeader: '$start-$end',
      );
      gpsPoints.addAll(page.rows);
      if (page.rows.isEmpty ||
          page.rows.length < pageSize ||
          (page.totalCount != null && gpsPoints.length >= page.totalCount!)) {
        break;
      }
      start += pageSize;
    }

    final List<Map<String, Object?>> photoRows = await _getStagingJsonList(
      '/rest/v1/patrol_photos?patrol_id=eq.$patrolId&order=captured_at.asc',
    );

    final int declaredGps = (session['gps_point_count'] as num?)?.toInt() ?? 0;
    final int declaredPhotos = (session['photo_count'] as num?)?.toInt() ?? 0;
    if (gpsPoints.length != declaredGps || photoRows.length != declaredPhotos) {
      throw StateError(
        'Completeness mismatch for $patrolId: gps=${gpsPoints.length}/$declaredGps, photos=${photoRows.length}/$declaredPhotos',
      );
    }

    final List<LoopbackStoredPhoto> verifiedPhotos = <LoopbackStoredPhoto>[];
    for (final Map<String, Object?> photoMeta in photoRows) {
      final String storagePath = photoMeta['remote_storage_path']! as String;
      final int expectedSize = (photoMeta['file_size_bytes']! as num).toInt();
      final String expectedSha =
          (photoMeta['file_sha256']! as String).toLowerCase();

      final Uint8List bytes = await _downloadStorageObject(storagePath);
      if (bytes.length != expectedSize) {
        throw StateError(
          'Size mismatch for $storagePath: ${bytes.length} != $expectedSize',
        );
      }
      final String actualSha = sha256.convert(bytes).toString();
      if (actualSha != expectedSha) {
        throw StateError(
          'SHA-256 mismatch for $storagePath: $actualSha != $expectedSha',
        );
      }

      verifiedPhotos.add(
        LoopbackStoredPhoto(
          id: photoMeta['id']! as String,
          patrolId: patrolId,
          technicianId: photoMeta['technician_id']! as String,
          remoteStoragePath: storagePath,
          contentType: 'image/jpeg',
          bytes: bytes,
          sha256Hex: actualSha,
          metadata: photoMeta,
        ),
      );
    }

    final DateTime now = DateTime.now().toUtc();
    final String yyyymmdd =
        '${now.year.toString().padLeft(4, '0')}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final String serverReportCode = _ingestedReports[patrolId]?['server_report_code']
            as String? ??
        'BC-$yyyymmdd-${(++_reportCounter).toString().padLeft(4, '0')}';

    final Map<String, Object?> committed = <String, Object?>{
      'patrol_id': patrolId,
      'server_report_code': serverReportCode,
      'session': session,
      'report': reports.isNotEmpty ? reports.first : null,
      'gps_points': gpsPoints,
      'photos': verifiedPhotos,
      'ingested_at': now.toIso8601String(),
    };
    _ingestedReports[patrolId] = committed;
    _ingestedPatrolIds.add(patrolId);

    if (runCleanup) {
      final ({int statusCode, Map<String, Object?> body}) cleanupRes =
          await callCleanupPatrol(
        patrolId: patrolId,
        technicianId: session['technician_id'] as String?,
        verifiedGpsCount: gpsPoints.length,
        verifiedPhotoCount: verifiedPhotos.length,
        serverReportCode: serverReportCode,
      );
      if (cleanupRes.statusCode != HttpStatus.ok &&
          cleanupRes.statusCode != HttpStatus.notFound) {
        throw StateError(
          'cleanup-patrol failed (${cleanupRes.statusCode}): ${cleanupRes.body}',
        );
      }
    }

    return committed;
  }

  /// Thực thi vòng quét dự phòng 15 phút (Cron Sweep) với đồng hồ truyền vào được (`[now]`).
  Future<int> runCronSweep({DateTime? now}) async {
    final DateTime effectiveNow = (now ?? DateTime.now()).toUtc();
    final String cutoff =
        effectiveNow.subtract(const Duration(minutes: 5)).toIso8601String();
    final List<Map<String, Object?>> staleSessions = await _getStagingJsonList(
      '/rest/v1/patrol_sessions?status=eq.completed&submitted_at=lt.${Uri.encodeQueryComponent(cutoff)}',
    );
    int processed = 0;
    for (final Map<String, Object?> session in staleSessions) {
      final String patrolId = session['id']! as String;
      if (_ingestedPatrolIds.contains(patrolId)) {
        final Map<String, Object?>? existing = _ingestedReports[patrolId];
        final List<Map<String, Object?>> gps =
            (existing?['gps_points'] as List<Map<String, Object?>>?) ??
                const <Map<String, Object?>>[];
        final List<LoopbackStoredPhoto> photos =
            (existing?['photos'] as List<LoopbackStoredPhoto>?) ??
                const <LoopbackStoredPhoto>[];
        await callCleanupPatrol(
          patrolId: patrolId,
          technicianId: session['technician_id'] as String?,
          verifiedGpsCount: gps.length,
          verifiedPhotoCount: photos.length,
          serverReportCode: existing?['server_report_code'] as String?,
        );
      } else {
        await ingestAndCleanupPatrol(patrolId);
      }
      processed += 1;
    }
    return processed;
  }

  Future<({int statusCode, Map<String, Object?> body})> callCleanupPatrol({
    required String patrolId,
    String? technicianId,
    required int verifiedGpsCount,
    required int verifiedPhotoCount,
    String? serverReportCode,
  }) async {
    final HttpClientRequest req = await _httpClient.postUrl(
      Uri.parse('${stagingServer.baseUrl}/functions/v1/cleanup-patrol'),
    );
    req.headers.set(
      HttpHeaders.authorizationHeader,
      'Bearer ${stagingServer.serviceRoleKey}',
    );
    req.headers.set('X-Cleanup-Secret', stagingServer.cleanupSecret);
    req.headers.contentType = ContentType.json;
    req.write(
      jsonEncode(<String, Object?>{
        'patrol_id': patrolId,
        'technician_id': ?technicianId,
        'verified_gps_count': verifiedGpsCount,
        'verified_photo_count': verifiedPhotoCount,
        'server_report_code': ?serverReportCode,
        'verified_at': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    final HttpClientResponse res = await req.close();
    final Uint8List bytes = await _readResponseBytes(res);
    final Object? decoded = _tryDecodeJson(bytes);
    return (
      statusCode: res.statusCode,
      body: decoded is Map<String, dynamic>
          ? Map<String, Object?>.from(decoded)
          : <String, Object?>{},
    );
  }

  Future<List<Map<String, Object?>>> _getStagingJsonList(String pathAndQuery) async {
    final ({List<Map<String, Object?>> rows, int? totalCount}) res =
        await _getStagingPagedList(pathAndQuery);
    return res.rows;
  }

  Future<({List<Map<String, Object?>> rows, int? totalCount})>
      _getStagingPagedList(
    String pathAndQuery, {
    String? rangeHeader,
  }) async {
    final HttpClientRequest req = await _httpClient.getUrl(
      Uri.parse('${stagingServer.baseUrl}$pathAndQuery'),
    );
    req.headers.set(
      HttpHeaders.authorizationHeader,
      'Bearer ${stagingServer.serviceRoleKey}',
    );
    req.headers.set('apikey', stagingServer.serviceRoleKey);
    req.headers.set('Prefer', 'count=exact');
    if (rangeHeader != null) {
      req.headers.set('Range', rangeHeader);
    }
    final HttpClientResponse res = await req.close();
    final Uint8List bytes = await _readResponseBytes(res);
    if (res.statusCode != HttpStatus.ok &&
        res.statusCode != HttpStatus.partialContent) {
      throw StateError(
        'Staging GET $pathAndQuery failed (${res.statusCode}): ${utf8.decode(bytes)}',
      );
    }
    int? totalCount;
    final String? contentRange = res.headers.value('content-range');
    if (contentRange != null && contentRange.contains('/')) {
      totalCount = int.tryParse(contentRange.split('/').last.trim());
    }
    final Object? decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! List<dynamic>) {
      return (rows: <Map<String, Object?>>[], totalCount: totalCount);
    }
    return (
      rows: decoded
          .whereType<Map<String, dynamic>>()
          .map(Map<String, Object?>.from)
          .toList(),
      totalCount: totalCount,
    );
  }

  Future<Uint8List> _downloadStorageObject(String storagePath) async {
    final HttpClientRequest req = await _httpClient.getUrl(
      Uri.parse(
        '${stagingServer.baseUrl}/storage/v1/object/patrol-photos/$storagePath',
      ),
    );
    req.headers.set(
      HttpHeaders.authorizationHeader,
      'Bearer ${stagingServer.serviceRoleKey}',
    );
    req.headers.set('apikey', stagingServer.serviceRoleKey);
    final HttpClientResponse res = await req.close();
    final Uint8List bytes = await _readResponseBytes(res);
    if (res.statusCode != HttpStatus.ok) {
      throw StateError(
        'Storage GET $storagePath failed (${res.statusCode}): ${utf8.decode(bytes)}',
      );
    }
    return bytes;
  }

  static Future<Uint8List> _readResponseBytes(HttpClientResponse res) async {
    final BytesBuilder builder = BytesBuilder(copy: false);
    await for (final List<int> chunk in res) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  static Object? _tryDecodeJson(Uint8List bytes) {
    try {
      return jsonDecode(utf8.decode(bytes));
    } catch (_) {
      return null;
    }
  }
}

class _DirectAuthSession {
  const _DirectAuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
    required this.user,
  });

  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;
  final LoopbackUserAccount user;
}

/// Loopback server tương thích 100% với `mock_server` cho `DirectServerSyncAdapter`,
/// bổ sung `GET /patrols/{id}` (đối soát `409`) và hàng đợi tiêm lỗi `LoopbackFaultRule`.
class DirectRestLoopbackServer {
  DirectRestLoopbackServer({
    this.maxGpsBatchBytes = 512 * 1024,
    this.maxPhotoBytes = 10 * 1024 * 1024,
    List<LoopbackUserAccount>? users,
  }) {
    final List<LoopbackUserAccount> seeded =
        users ?? const <LoopbackUserAccount>[LoopbackUserAccount.defaultTech];
    for (final LoopbackUserAccount u in seeded) {
      _usersByEmail[u.email.toLowerCase()] = u;
    }
  }

  int maxGpsBatchBytes;
  int maxPhotoBytes;
  bool maintenanceMode = false;
  bool forceNext500 = false;
  final List<LoopbackFaultRule> faultQueue = <LoopbackFaultRule>[];

  HttpServer? _server;
  StreamSubscription<HttpRequest>? _sub;

  int _requestCounter = 0;
  int _tokenCounter = 0;
  int _reportCounter = 0;

  final Map<String, LoopbackUserAccount> _usersByEmail =
      <String, LoopbackUserAccount>{};
  final Map<String, _DirectAuthSession> _sessionsByAccessToken =
      <String, _DirectAuthSession>{};
  final Map<String, _DirectAuthSession> _sessionsByRefreshToken =
      <String, _DirectAuthSession>{};

  final Map<String, Map<String, Object?>> _patrolSessions =
      <String, Map<String, Object?>>{};
  final Map<String, Map<String, Map<String, Object?>>> _gpsPointsByPatrol =
      <String, Map<String, Map<String, Object?>>>{};
  final Map<String, Map<String, LoopbackStoredPhoto>> _photosByPatrol =
      <String, Map<String, LoopbackStoredPhoto>>{};
  final Map<String, Map<String, Object?>> _reportsByPatrol =
      <String, Map<String, Object?>>{};
  final List<LoopbackHttpRequestLog> _requestLog =
      <LoopbackHttpRequestLog>[];

  bool get isRunning => _server != null;

  int get port {
    final HttpServer? s = _server;
    if (s == null) {
      throw StateError('DirectRestLoopbackServer has not been started.');
    }
    return s.port;
  }

  String get baseUrl => 'http://${_server!.address.address}:$port';

  String get apiV1BaseUrl => '$baseUrl/api/v1';

  Map<String, Map<String, Object?>> get patrolSessions =>
      Map<String, Map<String, Object?>>.unmodifiable(_patrolSessions);

  Map<String, Map<String, Map<String, Object?>>> get gpsPointsByPatrol =>
      Map<String, Map<String, Map<String, Object?>>>.unmodifiable(
        _gpsPointsByPatrol,
      );

  Map<String, Map<String, LoopbackStoredPhoto>> get photosByPatrol =>
      Map<String, Map<String, LoopbackStoredPhoto>>.unmodifiable(
        _photosByPatrol,
      );

  Map<String, Map<String, Object?>> get reportsByPatrol =>
      Map<String, Map<String, Object?>>.unmodifiable(_reportsByPatrol);

  List<LoopbackHttpRequestLog> get requestLog =>
      List<LoopbackHttpRequestLog>.unmodifiable(_requestLog);

  void registerUser(LoopbackUserAccount account) {
    _usersByEmail[account.email.toLowerCase()] = account;
  }

  void enqueueFault(LoopbackFaultRule rule) {
    faultQueue.add(rule);
  }

  void expireAllAccessTokens() {
    final DateTime expired =
        DateTime.now().toUtc().subtract(const Duration(minutes: 5));
    for (final String token in _sessionsByAccessToken.keys.toList()) {
      final _DirectAuthSession existing = _sessionsByAccessToken[token]!;
      final _DirectAuthSession updated = _DirectAuthSession(
        accessToken: existing.accessToken,
        refreshToken: existing.refreshToken,
        expiresAt: expired,
        user: existing.user,
      );
      _sessionsByAccessToken[token] = updated;
      _sessionsByRefreshToken[existing.refreshToken] = updated;
    }
  }

  Future<void> start({String host = '127.0.0.1', int port = 0}) async {
    if (_server != null) {
      return;
    }
    _server = await HttpServer.bind(host, port);
    _sub = _server!.listen(_handleRequest);
  }

  Future<void> stop() async {
    final HttpServer? s = _server;
    _server = null;
    await _sub?.cancel();
    _sub = null;
    if (s != null) {
      await s.close(force: true);
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final String reqId = 'req_${++_requestCounter}';
    try {
      final Uint8List bodyBytes = await _readRequestBytes(request);
      final String normalizedPath = _normalizePath(request.uri.path);
      final String method = request.method.toUpperCase();
      final Map<String, String> reqHeaders =
          _extractLowercaseHeaders(request.headers);
      _requestLog.add(
        LoopbackHttpRequestLog(
          method: method,
          path: normalizedPath,
          queryParameters:
              Map<String, String>.unmodifiable(request.uri.queryParameters),
          headers: reqHeaders,
          bodyBytesLength: bodyBytes.length,
          jsonBody: _tryDecodeJsonBodyIfApplicable(reqHeaders, bodyBytes),
        ),
      );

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

      final LoopbackFaultRule? fault =
          _consumeMatchingFault(method, normalizedPath);
      if (fault != null) {
        await _sendError(
          request.response,
          statusCode: fault.statusCode,
          code: fault.errorCode ?? 'INJECTED_FAULT',
          message: fault.message ?? 'Injected fault ${fault.statusCode}',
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

      final _DirectAuthSession? auth = _authenticate(request);
      if (auth == null) {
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

      if (segments.length == 2 && segments[0] == 'patrols') {
        if (method == 'PUT') {
          await _handleUpsertPatrol(
            request,
            auth,
            segments[1],
            bodyBytes,
            reqId,
          );
          return;
        }
        if (method == 'GET') {
          await _handleGetPatrol(request, auth, segments[1], reqId);
          return;
        }
      }

      if (segments.length == 3 &&
          segments[0] == 'patrols' &&
          segments[2] == 'gps-batch' &&
          method == 'POST') {
        await _handleGpsBatch(request, auth, segments[1], bodyBytes, reqId);
        return;
      }

      if (segments.length == 3 &&
          segments[0] == 'patrols' &&
          segments[2] == 'photos' &&
          method == 'POST') {
        await _handleUploadPhoto(request, auth, segments[1], bodyBytes, reqId);
        return;
      }

      if (segments.length == 3 &&
          segments[0] == 'patrols' &&
          segments[2] == 'submit' &&
          method == 'POST') {
        await _handleSubmitReport(
          request,
          auth,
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
        message: 'Lỗi xử lý nội bộ: $e',
        requestId: reqId,
      );
    }
  }

  LoopbackFaultRule? _consumeMatchingFault(String method, String path) {
    for (final LoopbackFaultRule rule in faultQueue) {
      if (rule.matches(method, path)) {
        rule.remainingHits -= 1;
        return rule;
      }
    }
    return null;
  }

  String _normalizePath(String path) {
    if (path == '/api/v1') {
      return '/';
    }
    if (path.startsWith('/api/v1/')) {
      return path.substring('/api/v1'.length);
    }
    return path;
  }

  _DirectAuthSession? _authenticate(HttpRequest request) {
    final String? authHeader =
        request.headers.value(HttpHeaders.authorizationHeader);
    if (authHeader == null || !authHeader.startsWith('Bearer ')) {
      return null;
    }
    final String token = authHeader.substring('Bearer '.length).trim();
    final _DirectAuthSession? session = _sessionsByAccessToken[token];
    if (session == null) {
      return null;
    }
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
    await _writeJsonResponse(
      request.response,
      HttpStatus.ok,
      <String, Object?>{
        'status': 'ok',
        'service': 'fiberpatrol-internal-api',
        'version': '1.0.0',
        'server_time': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  Future<void> _handleLogin(
    HttpRequest request,
    Uint8List bodyBytes,
    String reqId,
  ) async {
    final Map<String, Object?>? body = _decodeJsonObject(bodyBytes);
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

    final LoopbackUserAccount? user =
        _usersByEmail[emailRaw.trim().toLowerCase()];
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

    final _DirectAuthSession session = _issueTokens(user);
    await _writeJsonResponse(
      request.response,
      HttpStatus.ok,
      <String, Object?>{
        'access_token': session.accessToken,
        'refresh_token': session.refreshToken,
        'token_type': 'Bearer',
        'expires_at': session.expiresAt.toUtc().toIso8601String(),
        'technician': <String, Object?>{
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
    final Map<String, Object?>? body = _decodeJsonObject(bodyBytes);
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

    final String? rt = _asNonEmptyString(body['refresh_token']);
    if (rt == null) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unauthorized,
        code: 'INVALID_REFRESH_TOKEN',
        message: 'Refresh token không hợp lệ.',
        requestId: reqId,
      );
      return;
    }

    final _DirectAuthSession? existing = _sessionsByRefreshToken[rt.trim()];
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
    final _DirectAuthSession renewed = _issueTokens(existing.user);

    await _writeJsonResponse(
      request.response,
      HttpStatus.ok,
      <String, Object?>{
        'access_token': renewed.accessToken,
        'refresh_token': renewed.refreshToken,
        'token_type': 'Bearer',
        'expires_at': renewed.expiresAt.toUtc().toIso8601String(),
      },
    );
  }

  _DirectAuthSession _issueTokens(LoopbackUserAccount user) {
    final int seq = ++_tokenCounter;
    final String access = 'at_mock_${seq}_${user.technicianId}';
    final String refresh = 'rt_mock_${seq}_${user.technicianId}';
    final DateTime expiresAt =
        DateTime.now().toUtc().add(const Duration(hours: 8));
    final _DirectAuthSession session = _DirectAuthSession(
      accessToken: access,
      refreshToken: refresh,
      expiresAt: expiresAt,
      user: user,
    );
    _sessionsByAccessToken[access] = session;
    _sessionsByRefreshToken[refresh] = session;
    return session;
  }

  Future<void> _handleGetPatrol(
    HttpRequest request,
    _DirectAuthSession auth,
    String patrolId,
    String reqId,
  ) async {
    final Map<String, Object?>? session = _patrolSessions[patrolId];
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
    if (session['technician_id'] != auth.user.technicianId) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.forbidden,
        code: 'FORBIDDEN',
        message: 'Không có quyền truy cập phiên tuần tra của người khác.',
        requestId: reqId,
      );
      return;
    }
    final Map<String, Object?>? report = _reportsByPatrol[patrolId];
    await _writeJsonResponse(
      request.response,
      HttpStatus.ok,
      <String, Object?>{
        ...session,
        'gps_point_count': _gpsPointsByPatrol[patrolId]?.length ?? 0,
        'photo_count': _photosByPatrol[patrolId]?.length ?? 0,
        if (report != null)
          'server_report_code': report['server_report_code'],
      },
    );
  }

  Future<void> _handleUpsertPatrol(
    HttpRequest request,
    _DirectAuthSession auth,
    String patrolId,
    Uint8List bodyBytes,
    String reqId,
  ) async {
    final Map<String, Object?>? body = _decodeJsonObject(bodyBytes);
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
          details: <String, Object?>{'field': field},
          requestId: reqId,
        );
        return;
      }
    }

    if (body['id'] != patrolId) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unprocessableEntity,
        code: 'PATROL_ID_MISMATCH',
        message: 'Trường id trong payload không khớp path {patrol_id}.',
        requestId: reqId,
      );
      return;
    }

    if (body['technician_id'] != auth.user.technicianId) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.forbidden,
        code: 'FORBIDDEN',
        message: 'Không có quyền tạo/cập nhật phiên tuần tra của người khác.',
        requestId: reqId,
      );
      return;
    }

    final Map<String, Object?>? existing = _patrolSessions[patrolId];
    if (existing != null &&
        existing['technician_id'] != auth.user.technicianId) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.forbidden,
        code: 'FORBIDDEN',
        message: 'Không có quyền truy cập phiên tuần tra của người khác.',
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
        details: <String, Object?>{'status': body['status']},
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
    _patrolSessions[patrolId] = Map<String, Object?>.from(body);
    _gpsPointsByPatrol.putIfAbsent(
      patrolId,
      () => <String, Map<String, Object?>>{},
    );
    _photosByPatrol.putIfAbsent(
      patrolId,
      () => <String, LoopbackStoredPhoto>{},
    );

    await _writeJsonResponse(
      request.response,
      isNew ? HttpStatus.created : HttpStatus.ok,
      <String, Object?>{
        'patrol_id': patrolId,
        'status': status,
        'server_received_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  Future<void> _handleGpsBatch(
    HttpRequest request,
    _DirectAuthSession auth,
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
        details: <String, Object?>{
          'max_bytes': maxGpsBatchBytes,
          'actual_bytes': bodyBytes.length,
        },
        requestId: reqId,
      );
      return;
    }

    final Map<String, Object?>? session = _patrolSessions[patrolId];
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
    if (session['technician_id'] != auth.user.technicianId) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.forbidden,
        code: 'FORBIDDEN',
        message: 'Không có quyền đẩy GPS cho phiên tuần tra của người khác.',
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

    final Map<String, Object?>? body = _decodeJsonObject(bodyBytes);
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

    final List<({String id, Map<String, Object?> data})> validated =
        <({String id, Map<String, Object?> data})>[];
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
      final int? seq = item['sequence_no'] is int ? item['sequence_no'] as int : null;
      final int? seg = item['segment_index'] is int ? item['segment_index'] as int : null;
      final num? lat = _asFiniteNum(item['latitude']);
      final num? lng = _asFiniteNum(item['longitude']);
      final num? acc = _asFiniteNum(item['accuracy']);
      final num? spd = _asFiniteNum(item['speed']);
      final DateTime? ts = _asIsoDateTime(item['timestamp']);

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
          acc == null ||
          acc < 0.0 ||
          spd == null ||
          spd < 0.0 ||
          ts == null) {
        await _sendError(
          request.response,
          statusCode: HttpStatus.unprocessableEntity,
          code: 'INVALID_WGS84_OR_POINT',
          message: 'Tọa độ GPS nằm ngoài miền WGS84 hoặc thiếu trường hợp lệ.',
          requestId: reqId,
        );
        return;
      }
      validated.add((id: id, data: Map<String, Object?>.from(item)));
    }

    final Map<String, Map<String, Object?>> store =
        _gpsPointsByPatrol.putIfAbsent(
      patrolId,
      () => <String, Map<String, Object?>>{},
    );
    final List<String> acceptedIds = <String>[];
    final List<String> duplicateIds = <String>[];

    for (final ({String id, Map<String, Object?> data}) pt in validated) {
      if (store.containsKey(pt.id)) {
        duplicateIds.add(pt.id);
      } else {
        store[pt.id] = pt.data;
        acceptedIds.add(pt.id);
      }
    }

    await _writeJsonResponse(
      request.response,
      HttpStatus.ok,
      <String, Object?>{
        'patrol_id': patrolId,
        'accepted_ids': acceptedIds,
        'duplicate_ids': duplicateIds,
        'server_received_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  Future<void> _handleUploadPhoto(
    HttpRequest request,
    _DirectAuthSession auth,
    String patrolId,
    Uint8List bodyBytes,
    String reqId,
  ) async {
    final Map<String, Object?>? session = _patrolSessions[patrolId];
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
    if (session['technician_id'] != auth.user.technicianId) {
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

    final String? boundary = _extractMultipartBoundary(
      request.headers.value(HttpHeaders.contentTypeHeader),
    );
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

    late final _ParsedMultipartData form;
    try {
      form = _parseMultipartBody(bodyBytes: bodyBytes, boundary: boundary);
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

    final _ParsedMultipartPart? filePart = form.findByName('file');
    final _ParsedMultipartPart? metadataPart = form.findByName('metadata');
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
        message: 'Ảnh vượt quá dung lượng tối đa máy chủ cho phép.',
        details: <String, Object?>{
          'max_bytes': maxPhotoBytes,
          'actual_bytes': filePart.bytes.length,
        },
        requestId: reqId,
      );
      return;
    }

    final Map<String, Object?>? metadata = _decodeJsonObject(metadataPart.bytes);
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
    final int? declaredSize = metadata['file_size_bytes'] is int
        ? metadata['file_size_bytes'] as int
        : null;
    final String? declaredSha = _asNonEmptyString(metadata['file_sha256']);
    final num? lat = _asFiniteNum(metadata['latitude']);
    final num? lng = _asFiniteNum(metadata['longitude']);
    final DateTime? capturedAt = _asIsoDateTime(metadata['captured_at']);
    final String? watermarkText =
        metadata['watermark_text'] is String ? metadata['watermark_text'] as String : null;

    if (photoId == null ||
        metaPatrolId != patrolId ||
        techId == null ||
        declaredSize == null ||
        declaredSize <= 0 ||
        declaredSha == null ||
        lat == null ||
        lat < -90.0 ||
        lat > 90.0 ||
        lng == null ||
        lng < -180.0 ||
        lng > 180.0 ||
        capturedAt == null ||
        watermarkText == null) {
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
            'Tệp ảnh tải lên không đúng định dạng JPEG hợp lệ (thiếu SOI/EOI).',
        requestId: reqId,
      );
      return;
    }

    final String actualSha = sha256.convert(filePart.bytes).toString();
    if (actualSha != declaredSha.toLowerCase()) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.unprocessableEntity,
        code: 'SHA256_MISMATCH',
        message:
            'Mã kiểm tra SHA-256 của ảnh tải lên không khớp với dữ liệu nhị phân.',
        requestId: reqId,
      );
      return;
    }

    final Map<String, LoopbackStoredPhoto> photoStore =
        _photosByPatrol.putIfAbsent(
      patrolId,
      () => <String, LoopbackStoredPhoto>{},
    );
    final LoopbackStoredPhoto? existing = photoStore[photoId];
    if (existing != null) {
      await _writeJsonResponse(
        request.response,
        HttpStatus.ok,
        <String, Object?>{
          'photo_id': existing.id,
          'patrol_id': patrolId,
          'remote_storage_path': existing.remoteStoragePath,
          'status': 'stored',
          'server_received_at': DateTime.now().toUtc().toIso8601String(),
        },
      );
      return;
    }

    final DateTime utc = capturedAt.toUtc();
    final String yyyy = utc.year.toString().padLeft(4, '0');
    final String mm = utc.month.toString().padLeft(2, '0');
    final String dd = utc.day.toString().padLeft(2, '0');
    final String remotePath = '$yyyy/$mm/$dd/$patrolId/$photoId.jpg';

    photoStore[photoId] = LoopbackStoredPhoto(
      id: photoId,
      patrolId: patrolId,
      technicianId: techId,
      remoteStoragePath: remotePath,
      contentType: 'image/jpeg',
      bytes: filePart.bytes,
      sha256Hex: actualSha,
      metadata: metadata,
    );

    await _writeJsonResponse(
      request.response,
      HttpStatus.created,
      <String, Object?>{
        'photo_id': photoId,
        'patrol_id': patrolId,
        'remote_storage_path': remotePath,
        'status': 'stored',
        'server_received_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  Future<void> _handleSubmitReport(
    HttpRequest request,
    _DirectAuthSession auth,
    String patrolId,
    Uint8List bodyBytes,
    String reqId,
  ) async {
    final Map<String, Object?>? session = _patrolSessions[patrolId];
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
    if (session['technician_id'] != auth.user.technicianId) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.forbidden,
        code: 'FORBIDDEN',
        message: 'Không có quyền gửi báo cáo cho phiên tuần tra của người khác.',
        requestId: reqId,
      );
      return;
    }

    final Map<String, Object?>? body = _decodeJsonObject(bodyBytes);
    final String? reportId = body == null ? null : _asNonEmptyString(body['id']);
    final String? bodyPatrolId =
        body == null ? null : _asNonEmptyString(body['patrol_id']);
    final int? expectedGpsCount =
        body?['gps_point_count'] is int ? body!['gps_point_count'] as int : null;
    final int? expectedPhotoCount =
        body?['photo_count'] is int ? body!['photo_count'] as int : null;

    if (body == null ||
        reportId == null ||
        bodyPatrolId != patrolId ||
        expectedGpsCount == null ||
        expectedGpsCount < 0 ||
        expectedPhotoCount == null ||
        expectedPhotoCount < 0) {
      await _sendError(
        request.response,
        statusCode: HttpStatus.badRequest,
        code: 'INVALID_SUBMIT_PAYLOAD',
        message: 'Payload gửi báo cáo thiếu hoặc sai kiểu trường dữ liệu.',
        requestId: reqId,
      );
      return;
    }

    final Map<String, Object?>? existingReport = _reportsByPatrol[patrolId];
    if (existingReport != null) {
      if (existingReport['id'] == reportId) {
        await _writeJsonResponse(
          request.response,
          HttpStatus.ok,
          <String, Object?>{
            'patrol_id': patrolId,
            'report_id': reportId,
            'status': 'completed',
            'server_report_code': existingReport['server_report_code'],
            'ingested_at': existingReport['ingested_at'],
          },
        );
        return;
      }
      await _sendError(
        request.response,
        statusCode: HttpStatus.conflict,
        code: 'REPORT_ALREADY_SUBMITTED',
        message: 'Phiên tuần tra đã được gửi báo cáo trước đó với ID khác.',
        requestId: reqId,
      );
      return;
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
        details: <String, Object?>{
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

    _reportsByPatrol[patrolId] = <String, Object?>{
      ...body,
      'server_report_code': code,
      'ingested_at': ingestedAt,
    };

    await _writeJsonResponse(
      request.response,
      HttpStatus.ok,
      <String, Object?>{
        'patrol_id': patrolId,
        'report_id': reportId,
        'status': 'completed',
        'server_report_code': code,
        'ingested_at': ingestedAt,
      },
    );
  }

  static Map<String, Object?>? _decodeJsonObject(Uint8List bytes) {
    try {
      final Object? decoded = jsonDecode(utf8.decode(bytes));
      return decoded is Map<String, dynamic>
          ? Map<String, Object?>.from(decoded)
          : null;
    } catch (_) {
      return null;
    }
  }

  static String? _asNonEmptyString(Object? value) {
    if (value is! String || value.trim().isEmpty) {
      return null;
    }
    return value;
  }

  static num? _asFiniteNum(Object? value) {
    if (value is! num) {
      return null;
    }
    return value.isFinite ? value : null;
  }

  static DateTime? _asIsoDateTime(Object? value) {
    if (value is! String || value.trim().isEmpty) {
      return null;
    }
    return DateTime.tryParse(value);
  }

  static Future<void> _sendError(
    HttpResponse response, {
    required int statusCode,
    required String code,
    required String message,
    required String requestId,
    Map<String, Object?>? details,
  }) async {
    await _writeJsonResponse(
      response,
      statusCode,
      <String, Object?>{
        'error': <String, Object?>{
          'code': code,
          'message': message,
          'details': details ?? <String, Object?>{},
        },
        'request_id': requestId,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }
}
