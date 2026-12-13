import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/daos/reference_route_dao.dart';
import '../../domain/entities/lat_lng_point.dart';
import '../../domain/entities/reference_route_entity.dart';
import '../../domain/entities/reference_waypoint_entity.dart';
import '../../domain/entities/route_parse_exception.dart';
import '../../domain/repositories/i_route_reference_repository.dart';
import '../../domain/services/i_route_file_parser.dart';
import '../parsers/route_parser_factory.dart';

/// Triển khai kho lưu trữ tuyến cáp tham chiếu dựa trên Drift SQLite [ReferenceRouteDao].
class RouteReferenceRepositoryImpl implements IRouteReferenceRepository {
  RouteReferenceRepositoryImpl({
    required ReferenceRouteDao dao,
    IRouteFileParser parser = const RouteParserFactory(),
    Uuid uuid = const Uuid(),
  }) : this._(dao, parser, uuid);

  RouteReferenceRepositoryImpl._(
    this._dao,
    this._parser,
    this._uuid,
  );

  final ReferenceRouteDao _dao;
  final IRouteFileParser _parser;
  final Uuid _uuid;

  @override
  Stream<List<ReferenceRouteEntity>> watchAllRoutes() {
    return _dao.watchAllRoutes().map(
          (List<ReferenceRouteRow> rows) => rows.map(_mapRouteRow).toList(),
        );
  }

  @override
  Future<List<ReferenceRouteEntity>> getAllRoutes() async {
    final List<ReferenceRouteRow> rows = await _dao.getAllRoutes();
    return rows.map(_mapRouteRow).toList();
  }

  @override
  Future<ReferenceRouteEntity?> getRouteById(String routeId) async {
    final ReferenceRouteRow? row = await _dao.getRouteById(routeId);
    return row == null ? null : _mapRouteRow(row);
  }

  @override
  Stream<ReferenceRouteEntity?> watchRouteById(String routeId) {
    return _dao.watchRouteById(routeId).map(
          (ReferenceRouteRow? row) => row == null ? null : _mapRouteRow(row),
        );
  }

  @override
  Stream<List<ReferenceWaypointEntity>> watchWaypointsForRoute(String routeId) {
    return _dao.watchWaypointsForRoute(routeId).map(
          (List<ReferenceWaypointRow> rows) =>
              rows.map(_mapWaypointRow).toList(),
        );
  }

  @override
  Future<List<ReferenceWaypointEntity>> getWaypointsForRoute(
    String routeId,
  ) async {
    final List<ReferenceWaypointRow> rows =
        await _dao.getWaypointsForRoute(routeId);
    return rows.map(_mapWaypointRow).toList();
  }

  @override
  Future<ReferenceRouteEntity> importRouteFile(String filePath) async {
    final String trimmedPath = filePath.trim();
    if (trimmedPath.isEmpty) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: đường dẫn tệp không hợp lệ.',
      );
    }

    final Uint8List bytes;
    try {
      bytes = await File(trimmedPath).readAsBytes();
    } on FileSystemException catch (e) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: không thể mở tệp từ bộ nhớ thiết bị.',
        technicalDetail: e.message,
      );
    }

    return importRouteBytes(
      fileName: p.basename(trimmedPath),
      bytes: bytes,
    );
  }

  @override
  Future<ReferenceRouteEntity> importRouteBytes({
    required String fileName,
    required List<int> bytes,
  }) async {
    final ParsedRouteData parsed = await _parser.parseBytes(
      fileName: fileName,
      bytes: bytes,
    );
    return _persistParsedRoute(parsed);
  }

  @override
  Future<ReferenceRouteEntity> importRouteContent({
    required String fileName,
    required String content,
  }) async {
    final ParsedRouteData parsed = await _parser.parseContent(
      fileName: fileName,
      content: content,
    );
    return _persistParsedRoute(parsed);
  }

  @override
  Future<void> deleteRoute(String routeId) async {
    await _dao.deleteRouteById(routeId);
  }

  Future<ReferenceRouteEntity> _persistParsedRoute(ParsedRouteData parsed) async {
    final String routeId = _uuid.v4();
    final DateTime importedAt = DateTime.now().toUtc();
    final String polylinesJson = _encodePolylines(parsed.polylines);

    final ReferenceRoutesCompanion routeCompanion =
        ReferenceRoutesCompanion.insert(
      id: routeId,
      name: parsed.name,
      sourceFormat: parsed.sourceFormat.storageValue,
      originalFileName: parsed.originalFileName,
      polylinesJson: polylinesJson,
      waypointCount: Value<int>(parsed.waypoints.length),
      minLat: parsed.minLat,
      maxLat: parsed.maxLat,
      minLng: parsed.minLng,
      maxLng: parsed.maxLng,
      importedAt: importedAt.toIso8601String(),
    );

    final List<ReferenceWaypointsCompanion> waypointCompanions =
        parsed.waypoints.map((ParsedWaypointData wp) {
      return ReferenceWaypointsCompanion.insert(
        id: _uuid.v4(),
        routeId: routeId,
        sequenceNo: wp.sequenceNo,
        name: Value<String?>(wp.name),
        waypointType: Value<String>(wp.waypointType.storageValue),
        note: Value<String?>(wp.note),
        latitude: wp.latitude,
        longitude: wp.longitude,
        altitude: Value<double?>(wp.altitude),
      );
    }).toList();

    await _dao.saveRouteWithWaypoints(
      route: routeCompanion,
      waypoints: waypointCompanions,
    );

    return ReferenceRouteEntity(
      id: routeId,
      name: parsed.name,
      sourceFormat: parsed.sourceFormat,
      originalFileName: parsed.originalFileName,
      polylines: parsed.polylines,
      waypointCount: parsed.waypoints.length,
      minLat: parsed.minLat,
      maxLat: parsed.maxLat,
      minLng: parsed.minLng,
      maxLng: parsed.maxLng,
      importedAt: importedAt,
    );
  }

  static String _encodePolylines(List<List<LatLngPoint>> polylines) {
    final List<List<List<double>>> encoded = polylines
        .map(
          (List<LatLngPoint> branch) => branch
              .map(
                (LatLngPoint pt) => <double>[pt.latitude, pt.longitude],
              )
              .toList(),
        )
        .toList();
    return jsonEncode(encoded);
  }

  static List<List<LatLngPoint>> _decodePolylines(String rawJson) {
    try {
      final Object? decoded = jsonDecode(rawJson);
      if (decoded is! List<dynamic>) return const <List<LatLngPoint>>[];
      final List<List<LatLngPoint>> result = <List<LatLngPoint>>[];
      for (final Object? branch in decoded) {
        if (branch is! List<dynamic>) continue;
        final List<LatLngPoint> points = <LatLngPoint>[];
        for (final Object? coord in branch) {
          if (coord is List<dynamic> && coord.length >= 2) {
            final Object? rawLat = coord[0];
            final Object? rawLng = coord[1];
            if (rawLat is num && rawLng is num) {
              points.add(
                LatLngPoint(
                  latitude: rawLat.toDouble(),
                  longitude: rawLng.toDouble(),
                ),
              );
            }
          }
        }
        if (points.isNotEmpty) {
          result.add(points);
        }
      }
      return result;
    } catch (_) {
      return const <List<LatLngPoint>>[];
    }
  }

  static ReferenceRouteEntity _mapRouteRow(ReferenceRouteRow row) {
    return ReferenceRouteEntity(
      id: row.id,
      name: row.name,
      sourceFormat: RouteSourceFormat.fromStorageValue(row.sourceFormat),
      originalFileName: row.originalFileName,
      polylines: _decodePolylines(row.polylinesJson),
      waypointCount: row.waypointCount,
      minLat: row.minLat,
      maxLat: row.maxLat,
      minLng: row.minLng,
      maxLng: row.maxLng,
      importedAt: DateTime.parse(row.importedAt).toUtc(),
    );
  }

  static ReferenceWaypointEntity _mapWaypointRow(ReferenceWaypointRow row) {
    return ReferenceWaypointEntity(
      id: row.id,
      routeId: row.routeId,
      sequenceNo: row.sequenceNo,
      name: row.name,
      waypointType: WaypointType.fromStorageValue(row.waypointType),
      note: row.note,
      latitude: row.latitude,
      longitude: row.longitude,
      altitude: row.altitude,
    );
  }
}
