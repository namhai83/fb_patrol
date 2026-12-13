import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/daos/gps_point_dao.dart';
import '../../../../core/utils/geo_math.dart';
import '../../domain/entities/photo_capture_models.dart';
import '../../domain/services/i_photo_gps_fix_resolver.dart';

/// Phân giải tọa độ GPS hợp lệ khi chụp ảnh, chặn tuyệt đối Null Island `(0.0, 0.0)`
/// theo thứ tự: Live Fix -> Điểm GPS hợp lệ mới nhất của phiên -> `Geolocator.getLastKnownPosition()`.
class PhotoGpsFixResolver implements IPhotoGpsFixResolver {
  PhotoGpsFixResolver({
    required this._gpsPointDao,
    Future<Position?> Function()? lastKnownPositionProvider,
  }) : _lastKnownPositionProvider =
            lastKnownPositionProvider ?? Geolocator.getLastKnownPosition;

  final GpsPointDao _gpsPointDao;
  final Future<Position?> Function() _lastKnownPositionProvider;

  @override
  Future<PhotoGpsFix?> resolveFix({
    required String patrolId,
    PhotoGpsFix? liveFix,
  }) async {
    if (liveFix != null && liveFix.isValid) {
      return liveFix;
    }

    final List<GpsPointRow> sessionPoints =
        await _gpsPointDao.getPointsForPatrol(patrolId);
    for (final GpsPointRow row in sessionPoints.reversed) {
      if (_isValidCoordinates(row.latitude, row.longitude)) {
        return PhotoGpsFix(
          latitude: row.latitude,
          longitude: row.longitude,
          altitude: row.altitude,
          accuracy: row.accuracy,
          capturedAt: DateTime.tryParse(row.timestamp)?.toUtc() ??
              DateTime.now().toUtc(),
          source: PhotoGpsFixSource.sessionLastPoint,
        );
      }
    }

    final Position? lastKnown = await _safeGetLastKnownPosition();
    if (lastKnown != null &&
        _isValidCoordinates(lastKnown.latitude, lastKnown.longitude)) {
      return PhotoGpsFix(
        latitude: lastKnown.latitude,
        longitude: lastKnown.longitude,
        altitude: lastKnown.hasAltitude ? lastKnown.altitude : null,
        accuracy: lastKnown.hasAccuracy ? lastKnown.accuracy : null,
        capturedAt: lastKnown.timestamp.toUtc(),
        source: PhotoGpsFixSource.deviceLastKnown,
      );
    }

    return null;
  }

  Future<Position?> _safeGetLastKnownPosition() async {
    try {
      return await _lastKnownPositionProvider();
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  static bool _isValidCoordinates(double latitude, double longitude) {
    return GeoMath.isValidWgs84(latitude, longitude) &&
        !GeoMath.isNullIsland(latitude, longitude);
  }
}
