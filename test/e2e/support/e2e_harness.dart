import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fiber_patrol/app.dart';
import 'package:fiber_patrol/core/config/app_env.dart';
import 'package:fiber_patrol/core/config/sync_config_provider.dart';
import 'package:fiber_patrol/core/constants/tracking_defaults.dart';
import 'package:fiber_patrol/core/database/app_database.dart';
import 'package:fiber_patrol/core/database/connection/database_connection.dart';
import 'package:fiber_patrol/features/settings/domain/entities/app_settings_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'media_fixtures.dart';

class _E2EPassthroughHttpOverrides extends HttpOverrides {}

/// Harness hộp đen (opaque-box) dùng cho toàn bộ suite E2E `test/e2e/`.
///
/// Cô lập hoàn toàn thư mục lưu trữ trên đĩa (`Directory.systemTemp`),
/// bọc `ProviderScope(retry: (retryCount, error) => null)`, và giả lập đúng
/// ranh giới plugin OS (`path_provider`, `geolocator`, `connectivity_plus`,
/// `flutter_foreground_task`, `shared_preferences`, `native_exif`, `camera`,
/// `flutter_secure_storage`) mà không nhập gói transitive `*_platform_interface`.
class FiberPatrolE2EHarness {
  FiberPatrolE2EHarness._({
    required this.env,
    required this.rootTempDir,
    required this.appDocDir,
    required this.tempDir,
    required this.supportDir,
    required this.cacheDir,
    required this.secureStorage,
    required this.database,
    required this.initialAppSettings,
    required this.ownsDatabase,
    required bool initialOnline,
  }) : _isOnline = initialOnline;

  static const MethodChannel _pathProviderChannel =
      MethodChannel('plugins.flutter.io/path_provider');
  static const MethodChannel _geolocatorChannel =
      MethodChannel('flutter.baseflow.com/geolocator');
  static const EventChannel _geolocatorUpdatesChannel =
      EventChannel('flutter.baseflow.com/geolocator_updates');
  static const EventChannel _geolocatorServiceChannel =
      EventChannel('flutter.baseflow.com/geolocator_service_updates');
  static const MethodChannel _connectivityChannel =
      MethodChannel('dev.fluttercommunity.plus/connectivity');
  static const EventChannel _connectivityStatusChannel =
      EventChannel('dev.fluttercommunity.plus/connectivity_status');
  static const MethodChannel _fgTaskChannel =
      MethodChannel('flutter_foreground_task/methods');
  static const MethodChannel _prefsChannel =
      MethodChannel('plugins.flutter.io/shared_preferences');
  static const MethodChannel _nativeExifChannel =
      MethodChannel('native_exif');
  static const MethodChannel _cameraChannel =
      MethodChannel('plugins.flutter.io/camera');

  final AppEnv env;
  final Directory rootTempDir;
  final Directory appDocDir;
  final Directory tempDir;
  final Directory supportDir;
  final Directory cacheDir;
  final Map<String, String> secureStorage;
  final AppDatabase database;
  final AppSettingsEntity? initialAppSettings;
  final bool ownsDatabase;

  final Map<String, Object> sharedPreferencesStore = <String, Object>{};
  final Map<String, Map<String, Object>> exifStoreByPath =
      <String, Map<String, Object>>{};
  final Map<int, String> _exifPathById = <int, String>{};
  final List<Map<String, Object?>> foregroundNotifications =
      <Map<String, Object?>>[];

  final StreamController<Map<String, Object?>> _gpsStreamController =
      StreamController<Map<String, Object?>>.broadcast();
  final StreamController<List<String>> _connectivityStreamController =
      StreamController<List<String>>.broadcast();
  final StreamController<int> _gpsServiceStreamController =
      StreamController<int>.broadcast();

  StreamSubscription<Map<String, Object?>>? _gpsStreamSub;
  StreamSubscription<List<String>>? _connectivityStreamSub;
  StreamSubscription<int>? _gpsServiceStreamSub;

  bool isForegroundServiceRunning = false;
  bool locationServiceEnabled = true;
  int locationPermissionIndex = 2; // LocationPermission.whileInUse / always
  Map<String, Object?>? lastKnownPositionMap;
  Uint8List? nextCapturedJpegBytes;
  int _exifIdCounter = 0;
  int _cameraIdCounter = 0;
  int _capturedFileCounter = 0;
  bool _isOnline;
  bool _disposed = false;

  bool get isOnline => _isOnline;

  static void ensureLoopbackHttpOverrides() {
    TestWidgetsFlutterBinding.ensureInitialized();
    if (HttpOverrides.current is! _E2EPassthroughHttpOverrides) {
      HttpOverrides.global = _E2EPassthroughHttpOverrides();
    }
  }

  static Future<T> runWithLoopbackHttp<T>(Future<T> Function() action) {
    return HttpOverrides.runWithHttpOverrides(
      action,
      _E2EPassthroughHttpOverrides(),
    );
  }

  static Future<FiberPatrolE2EHarness> create({
    AppEnv? env,
    Map<String, String>? initialSecureStorage,
    bool initialOnline = true,
    AppDatabase? database,
    AppSettingsEntity? initialAppSettings,
    bool useInMemoryDatabase = true,
  }) async {
    ensureLoopbackHttpOverrides();

    final Directory rootTempDir =
        Directory.systemTemp.createTempSync('fiber_patrol_e2e_');
    final Directory appDocDir = Directory(p.join(rootTempDir.path, 'docs'));
    final Directory tempDir = Directory(p.join(rootTempDir.path, 'tmp'));
    final Directory supportDir = Directory(p.join(rootTempDir.path, 'support'));
    final Directory cacheDir = Directory(p.join(rootTempDir.path, 'cache'));

    appDocDir.createSync(recursive: true);
    tempDir.createSync(recursive: true);
    supportDir.createSync(recursive: true);
    cacheDir.createSync(recursive: true);

    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final AppDatabase effectiveDb = database ??
        AppDatabase.forTesting(
          useInMemoryDatabase
              ? NativeDatabase.memory()
              : NativeDatabase(
                  File(p.join(appDocDir.path, TrackingDefaults.dbFileName)),
                ),
        );

    final Map<String, String> secureMap = <String, String>{
      ...?initialSecureStorage,
    };

    final FiberPatrolE2EHarness harness = FiberPatrolE2EHarness._(
      env: env ?? AppEnv.defaults(),
      rootTempDir: rootTempDir,
      appDocDir: appDocDir,
      tempDir: tempDir,
      supportDir: supportDir,
      cacheDir: cacheDir,
      secureStorage: secureMap,
      database: effectiveDb,
      initialAppSettings: initialAppSettings,
      ownsDatabase: database == null,
      initialOnline: initialOnline,
    );
    harness._installChannelMocks();
    return harness;
  }

  void _installChannelMocks() {
    FlutterSecureStorage.setMockInitialValues(secureStorage);

    final TestDefaultBinaryMessenger messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    messenger.setMockMethodCallHandler(_pathProviderChannel, (
      MethodCall call,
    ) async {
      switch (call.method) {
        case 'getTemporaryDirectory':
          return tempDir.path;
        case 'getApplicationSupportDirectory':
          return supportDir.path;
        case 'getApplicationDocumentsDirectory':
          return appDocDir.path;
        case 'getApplicationCacheDirectory':
          return cacheDir.path;
        case 'getLibraryDirectory':
          return supportDir.path;
        default:
          return appDocDir.path;
      }
    });

    messenger.setMockMethodCallHandler(_geolocatorChannel, (
      MethodCall call,
    ) async {
      switch (call.method) {
        case 'checkPermission':
        case 'requestPermission':
          return locationPermissionIndex;
        case 'isLocationServiceEnabled':
          return locationServiceEnabled;
        case 'getLocationAccuracy':
          return 1; // LocationAccuracyStatus.precise
        case 'getLastKnownPosition':
          return lastKnownPositionMap;
        case 'getCurrentPosition':
          return lastKnownPositionMap ??
              _buildPositionMap(
                latitude: 10.776889,
                longitude: 106.700806,
              );
        default:
          return null;
      }
    });

    messenger.setMockStreamHandler(
      _geolocatorUpdatesChannel,
      MockStreamHandler.inline(
        onListen: (Object? arguments, MockStreamHandlerEventSink events) async {
          await _gpsStreamSub?.cancel();
          _gpsStreamSub = _gpsStreamController.stream.listen(
            events.success,
            onError: (Object error, StackTrace stackTrace) {
              events.error(code: 'GPS_ERROR', message: error.toString());
            },
          );
        },
        onCancel: (Object? arguments) async {
          await _gpsStreamSub?.cancel();
          _gpsStreamSub = null;
        },
      ),
    );

    messenger.setMockStreamHandler(
      _geolocatorServiceChannel,
      MockStreamHandler.inline(
        onListen: (Object? arguments, MockStreamHandlerEventSink events) async {
          await _gpsServiceStreamSub?.cancel();
          _gpsServiceStreamSub = _gpsServiceStreamController.stream.listen(
            events.success,
          );
        },
        onCancel: (Object? arguments) async {
          await _gpsServiceStreamSub?.cancel();
          _gpsServiceStreamSub = null;
        },
      ),
    );

    messenger.setMockMethodCallHandler(_connectivityChannel, (
      MethodCall call,
    ) async {
      if (call.method == 'check') {
        return <String>[_isOnline ? 'wifi' : 'none'];
      }
      return null;
    });

    messenger.setMockStreamHandler(
      _connectivityStatusChannel,
      MockStreamHandler.inline(
        onListen: (Object? arguments, MockStreamHandlerEventSink events) async {
          await _connectivityStreamSub?.cancel();
          _connectivityStreamSub = _connectivityStreamController.stream.listen(
            events.success,
          );
        },
        onCancel: (Object? arguments) async {
          await _connectivityStreamSub?.cancel();
          _connectivityStreamSub = null;
        },
      ),
    );

    messenger.setMockMethodCallHandler(_fgTaskChannel, (
      MethodCall call,
    ) async {
      final Map<Object?, Object?> args = call.arguments is Map<Object?, Object?>
          ? call.arguments as Map<Object?, Object?>
          : const <Object?, Object?>{};
      switch (call.method) {
        case 'startService':
          isForegroundServiceRunning = true;
          foregroundNotifications.add(<String, Object?>{
            'action': 'startService',
            'notificationContentTitle': args['notificationContentTitle'],
            'notificationContentText': args['notificationContentText'],
          });
          return true;
        case 'restartService':
          isForegroundServiceRunning = true;
          return true;
        case 'updateService':
          foregroundNotifications.add(<String, Object?>{
            'action': 'updateService',
            'notificationContentTitle': args['notificationContentTitle'],
            'notificationContentText': args['notificationContentText'],
          });
          return true;
        case 'stopService':
          isForegroundServiceRunning = false;
          foregroundNotifications.add(<String, Object?>{
            'action': 'stopService',
          });
          return true;
        case 'isRunningService':
          return isForegroundServiceRunning;
        case 'attachedActivity':
        case 'isAppOnForeground':
        case 'isIgnoringBatteryOptimizations':
        case 'requestIgnoreBatteryOptimization':
          return true;
        case 'checkNotificationPermission':
        case 'requestNotificationPermission':
          return 0; // NotificationPermission.granted
        default:
          return true;
      }
    });

    messenger.setMockMethodCallHandler(_prefsChannel, (
      MethodCall call,
    ) async {
      final Map<Object?, Object?> args = call.arguments is Map<Object?, Object?>
          ? call.arguments as Map<Object?, Object?>
          : const <Object?, Object?>{};
      switch (call.method) {
        case 'getAll':
          return Map<String, Object>.from(sharedPreferencesStore);
        case 'getAllWithParameters':
          final String? prefix = args['prefix'] as String?;
          final Map<String, Object> filtered = <String, Object>{};
          sharedPreferencesStore.forEach((String k, Object v) {
            if (prefix == null || k.startsWith(prefix)) {
              filtered[k] = v;
            }
          });
          return filtered;
        case 'setString':
        case 'setBool':
        case 'setInt':
        case 'setDouble':
        case 'setStringList':
          final String? key = args['key'] as String?;
          final Object? val = args['value'];
          if (key != null && val != null) {
            sharedPreferencesStore[key] = val;
          }
          return true;
        case 'remove':
          final String? key = args['key'] as String?;
          if (key != null) {
            sharedPreferencesStore.remove(key);
          }
          return true;
        case 'clear':
          sharedPreferencesStore.clear();
          return true;
        case 'clearWithParameters':
          final String? prefix = args['prefix'] as String?;
          if (prefix == null) {
            sharedPreferencesStore.clear();
          } else {
            sharedPreferencesStore
                .removeWhere((String k, Object _) => k.startsWith(prefix));
          }
          return true;
        default:
          return null;
      }
    });

    messenger.setMockMethodCallHandler(_nativeExifChannel, (
      MethodCall call,
    ) async {
      switch (call.method) {
        case 'initPath':
          final String path = call.arguments as String;
          final int id = ++_exifIdCounter;
          _exifPathById[id] = path;
          exifStoreByPath.putIfAbsent(path, () => <String, Object>{});
          return id;
        case 'getAttribute':
          final Map<Object?, Object?> args =
              call.arguments as Map<Object?, Object?>;
          final int id = args['id']! as int;
          final String tag = args['tag']! as String;
          final String? path = _exifPathById[id];
          return path == null ? null : exifStoreByPath[path]?[tag];
        case 'getAttributes':
          final Map<Object?, Object?> args =
              call.arguments as Map<Object?, Object?>;
          final int id = args['id']! as int;
          final String? path = _exifPathById[id];
          if (path == null) {
            return null;
          }
          return Map<String, Object>.from(
            exifStoreByPath[path] ?? const <String, Object>{},
          );
        case 'setAttribute':
          final Map<Object?, Object?> args =
              call.arguments as Map<Object?, Object?>;
          final int id = args['id']! as int;
          final String tag = args['tag']! as String;
          final Object value = args['value']!;
          final String? path = _exifPathById[id];
          if (path != null) {
            exifStoreByPath.putIfAbsent(path, () => <String, Object>{})[tag] =
                value;
          }
          return null;
        case 'setAttributes':
          final Map<Object?, Object?> args =
              call.arguments as Map<Object?, Object?>;
          final int id = args['id']! as int;
          final Map<Object?, Object?> values =
              args['values']! as Map<Object?, Object?>;
          final String? path = _exifPathById[id];
          if (path != null) {
            final Map<String, Object> target =
                exifStoreByPath.putIfAbsent(path, () => <String, Object>{});
            values.forEach((Object? k, Object? v) {
              if (k is String && v != null) {
                target[k] = v;
              }
            });
          }
          return null;
        case 'close':
          final Map<Object?, Object?> args =
              call.arguments as Map<Object?, Object?>;
          final int id = args['id']! as int;
          _exifPathById.remove(id);
          return null;
        default:
          return null;
      }
    });

    messenger.setMockMethodCallHandler(_cameraChannel, (
      MethodCall call,
    ) async {
      switch (call.method) {
        case 'availableCameras':
          return <Map<String, Object>>[
            <String, Object>{
              'name': '0',
              'lensFacing': 'back',
              'sensorOrientation': 90,
            },
          ];
        case 'create':
          final int camId = ++_cameraIdCounter;
          return <String, Object>{'cameraId': camId};
        case 'initialize':
          return null;
        case 'takePicture':
          final String capturePath = p.join(
            tempDir.path,
            'cam_capture_${++_capturedFileCounter}.jpg',
          );
          final Uint8List bytes =
              nextCapturedJpegBytes ?? MediaFixtures.createValidJpeg();
          File(capturePath).writeAsBytesSync(bytes, flush: true);
          return capturePath;
        case 'dispose':
        case 'setFlashMode':
        case 'setExposureMode':
        case 'setFocusMode':
          return null;
        default:
          return null;
      }
    });
  }

  /// Phát một điểm GPS mới vào luồng `geolocator` và cập nhật `lastKnownPosition`.
  void emitPosition({
    required double latitude,
    required double longitude,
    double altitude = 0.0,
    double accuracy = 5.0,
    double speed = 0.0,
    DateTime? timestamp,
    bool updateLastKnown = true,
  }) {
    final Map<String, Object?> posMap = _buildPositionMap(
      latitude: latitude,
      longitude: longitude,
      altitude: altitude,
      accuracy: accuracy,
      speed: speed,
      timestamp: timestamp,
    );
    if (updateLastKnown) {
      lastKnownPositionMap = posMap;
    }
    if (!_gpsStreamController.isClosed) {
      _gpsStreamController.add(posMap);
    }
  }

  /// Chuyển đổi trạng thái mạng của `connectivity_plus`.
  void setOnline(bool online) {
    _isOnline = online;
    if (!_connectivityStreamController.isClosed) {
      _connectivityStreamController.add(<String>[online ? 'wifi' : 'none']);
    }
  }

  /// Khởi chạy `FiberPatrolApp` (hoặc widget kiểm thử) trong `ProviderScope`
  /// với `retry: (retryCount, error) => null` đúng chuẩn kiến trúc.
  Future<void> pumpApp(
    WidgetTester tester, {
    List<Override> extraOverrides = const <Override>[],
    Widget? homeOverride,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (int retryCount, Object error) => null,
        overrides: <Override>[
          appEnvProvider.overrideWithValue(env),
          appDatabaseProvider.overrideWithValue(database),
          if (initialAppSettings != null)
            initialAppSettingsProvider.overrideWithValue(initialAppSettings!),
          ...extraOverrides,
        ],
        child: homeOverride ?? const FiberPatrolApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Gỡ bỏ cây widget để `ProviderScope` hủy toàn bộ stream/notifier trước khi đóng CSDL.
  Future<void> unmountApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    await tester.pump(const Duration(seconds: 16));
  }

  static Map<String, Object?> _buildPositionMap({
    required double latitude,
    required double longitude,
    double altitude = 0.0,
    double accuracy = 5.0,
    double speed = 0.0,
    DateTime? timestamp,
  }) {
    return <String, Object?>{
      'latitude': latitude,
      'longitude': longitude,
      'timestamp': (timestamp ?? DateTime.now().toUtc()).millisecondsSinceEpoch,
      'altitude': altitude,
      'altitude_accuracy': 1.0,
      'accuracy': accuracy,
      'heading': 0.0,
      'heading_accuracy': 1.0,
      'speed': speed,
      'speed_accuracy': 0.5,
      'is_mocked': true,
    };
  }

  /// Giải phóng mọi channel mock, stream subscription, controller và thư mục tạm.
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;

    final TestDefaultBinaryMessenger messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    messenger.setMockMethodCallHandler(_pathProviderChannel, null);
    messenger.setMockMethodCallHandler(_geolocatorChannel, null);
    messenger.setMockStreamHandler(_geolocatorUpdatesChannel, null);
    messenger.setMockStreamHandler(_geolocatorServiceChannel, null);
    messenger.setMockMethodCallHandler(_connectivityChannel, null);
    messenger.setMockStreamHandler(_connectivityStatusChannel, null);
    messenger.setMockMethodCallHandler(_fgTaskChannel, null);
    messenger.setMockMethodCallHandler(_prefsChannel, null);
    messenger.setMockMethodCallHandler(_nativeExifChannel, null);
    messenger.setMockMethodCallHandler(_cameraChannel, null);

    await _gpsStreamSub?.cancel().timeout(const Duration(seconds: 1), onTimeout: () {});
    _gpsStreamSub = null;
    await _connectivityStreamSub?.cancel().timeout(const Duration(seconds: 1), onTimeout: () {});
    _connectivityStreamSub = null;
    await _gpsServiceStreamSub?.cancel().timeout(const Duration(seconds: 1), onTimeout: () {});
    _gpsServiceStreamSub = null;

    await _gpsStreamController.close().timeout(const Duration(seconds: 1), onTimeout: () {});
    await _connectivityStreamController.close().timeout(const Duration(seconds: 1), onTimeout: () {});
    await _gpsServiceStreamController.close().timeout(const Duration(seconds: 1), onTimeout: () {});

    FlutterSecureStorage.setMockInitialValues(const <String, String>{});

    if (ownsDatabase) {
      await database.close().timeout(const Duration(seconds: 2), onTimeout: () {});
    }

    if (rootTempDir.existsSync()) {
      rootTempDir.deleteSync(recursive: true);
    }
  }
}
