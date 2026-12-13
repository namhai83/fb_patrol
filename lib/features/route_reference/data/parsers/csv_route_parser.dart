import 'dart:math' as math;

import 'package:csv/csv.dart';

import '../../domain/entities/lat_lng_point.dart';
import '../../domain/entities/reference_route_entity.dart';
import '../../domain/entities/reference_waypoint_entity.dart';
import '../../domain/entities/route_parse_exception.dart';
import '../../domain/services/waypoint_classifier.dart';
import 'route_parse_helpers.dart';

/// Bộ đọc định dạng `.csv` thuần Dart (hỗ trợ UTF-8 BOM, `sep=`, dấu phân cách `,`/`;`/`\t`,
/// tiêu đề tiếng Việt/Anh và sắp xếp số học theo cột `stt`).
abstract final class CsvRouteParser {
  static const Set<String> _latHeaders = <String>{
    'lat',
    'latitude',
    'vido',
  };
  static const Set<String> _lngHeaders = <String>{
    'lng',
    'lon',
    'long',
    'longitude',
    'kinhdo',
  };
  static const Set<String> _nameHeaders = <String>{
    'name',
    'ten',
    'tendiem',
    'label',
    'moc',
  };
  static const Set<String> _sttHeaders = <String>{
    'stt',
    'seq',
    'sequenceno',
    'order',
    'thutu',
  };
  static const Set<String> _typeHeaders = <String>{
    'type',
    'loai',
    'waypointtype',
    'loaimoc',
  };
  static const Set<String> _noteHeaders = <String>{
    'note',
    'ghichu',
    'description',
    'mota',
  };
  static const Set<String> _altHeaders = <String>{
    'alt',
    'altitude',
    'docao',
    'elevation',
  };

  static ParsedRouteData parseSync({
    required String fileName,
    required String content,
  }) {
    final String withoutBom = RouteParseHelpers.stripBomAndValidateNonEmpty(
      content,
    );

    final ({String? explicitDelimiter, String body}) sepParsed =
        _extractSepDirective(withoutBom);
    if (sepParsed.body.trim().isEmpty) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: tệp CSV thiếu dòng tiêu đề hoặc không có dữ liệu tọa độ.',
      );
    }

    final String delimiter =
        sepParsed.explicitDelimiter ?? _detectDelimiterQuoteAware(sepParsed.body);

    final List<List<dynamic>> rows;
    try {
      rows = Csv(
        fieldDelimiter: delimiter,
        autoDetect: false,
        skipEmptyLines: true,
        dynamicTyping: false,
      ).decode(sepParsed.body);
    } on FormatException catch (e) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: cấu trúc tệp CSV không hợp lệ.',
        technicalDetail: e.message,
      );
    }

    if (rows.length < 2) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: tệp CSV thiếu dòng tiêu đề hoặc không có dữ liệu tọa độ.',
      );
    }

    final List<String> rawHeaders = rows.first
        .map((dynamic cell) => cell.toString().trim())
        .toList();
    final _CsvColumnMap colMap = _resolveColumns(rawHeaders);

    if (colMap.latIndex == null || colMap.lngIndex == null) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: tệp CSV thiếu cột vĩ độ (lat/latitude/vĩ độ) hoặc kinh độ (lng/lon/longitude/kinh độ).',
      );
    }

    final List<_ParsedCsvRow> parsedRows = <_ParsedCsvRow>[];
    for (int rowIndex = 1; rowIndex < rows.length; rowIndex++) {
      final List<dynamic> row = rows[rowIndex];
      final bool isAllBlank = row.every(
        (dynamic cell) => cell.toString().trim().isEmpty,
      );
      if (isAllBlank) continue;

      final String rawLat = _cellAt(row, colMap.latIndex);
      final String rawLng = _cellAt(row, colMap.lngIndex);
      final double? lat = double.tryParse(rawLat);
      final double? lng = double.tryParse(rawLng);
      if (lat == null || lng == null) {
        throw RouteParseException(
          messageVi:
              'Không thể đọc file tuyến cáp: dòng ${rowIndex + 1} trong CSV có tọa độ lat/lng không phải số hợp lệ.',
          technicalDetail: 'row=${rowIndex + 1}, lat="$rawLat", lng="$rawLng"',
        );
      }

      double? alt;
      if (colMap.altIndex != null) {
        final String rawAlt = _cellAt(row, colMap.altIndex);
        if (rawAlt.isNotEmpty) {
          alt = double.tryParse(rawAlt);
          if (alt == null) {
            throw RouteParseException(
              messageVi:
                  'Không thể đọc file tuyến cáp: dòng ${rowIndex + 1} trong CSV có cao độ không phải số hợp lệ.',
              technicalDetail: 'row=${rowIndex + 1}, alt="$rawAlt"',
            );
          }
        }
      }

      final LatLngPoint point = RouteParseHelpers.buildValidatedPoint(
        latitude: lat,
        longitude: lng,
        altitude: alt,
        contextHint: 'CSV dòng ${rowIndex + 1}',
      );

      double? numericStt;
      if (colMap.sttIndex != null) {
        final String rawStt = _cellAt(row, colMap.sttIndex);
        if (rawStt.isNotEmpty) {
          numericStt = double.tryParse(rawStt);
          if (numericStt == null || !numericStt.isFinite) {
            throw RouteParseException(
              messageVi:
                  'Không thể đọc file tuyến cáp: dòng ${rowIndex + 1} trong CSV có giá trị stt không hợp lệ.',
              technicalDetail: 'row=${rowIndex + 1}, stt="$rawStt"',
            );
          }
        }
      }

      final String? name = RouteParseHelpers.nullIfBlank(
        _cellAt(row, colMap.nameIndex),
      );
      final String? explicitType = RouteParseHelpers.nullIfBlank(
        _cellAt(row, colMap.typeIndex),
      );
      final String? note = RouteParseHelpers.nullIfBlank(
        _cellAt(row, colMap.noteIndex),
      );

      parsedRows.add(
        _ParsedCsvRow(
          originalIndex: parsedRows.length,
          numericStt: numericStt,
          point: point,
          name: name,
          explicitType: explicitType,
          note: note,
        ),
      );
    }

    if (parsedRows.isEmpty) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: không tìm thấy dòng dữ liệu tọa độ nào trong tệp CSV.',
      );
    }

    final bool hasAnyStt = parsedRows.any(
      (_ParsedCsvRow r) => r.numericStt != null,
    );
    if (hasAnyStt) {
      parsedRows.sort((_ParsedCsvRow a, _ParsedCsvRow b) {
        final double? sa = a.numericStt;
        final double? sb = b.numericStt;
        if (sa != null && sb != null) {
          final int cmp = sa.compareTo(sb);
          if (cmp != 0) return cmp;
        } else if (sa != null) {
          return -1;
        } else if (sb != null) {
          return 1;
        }
        return a.originalIndex.compareTo(b.originalIndex);
      });
    }

    final List<LatLngPoint> polylinePoints = <LatLngPoint>[];
    final List<ParsedWaypointData> waypoints = <ParsedWaypointData>[];

    for (int i = 0; i < parsedRows.length; i++) {
      final _ParsedCsvRow item = parsedRows[i];
      polylinePoints.add(item.point);
      final WaypointType wpType = WaypointClassifier.classify(
        explicitType: item.explicitType,
        name: item.name,
        description: item.note,
      );
      waypoints.add(
        ParsedWaypointData(
          sequenceNo: i,
          name: item.name,
          waypointType: wpType,
          note: item.note,
          latitude: item.point.latitude,
          longitude: item.point.longitude,
          altitude: item.point.altitude,
        ),
      );
    }

    final List<List<LatLngPoint>> polylines = polylinePoints.length >= 2
        ? <List<LatLngPoint>>[polylinePoints]
        : const <List<LatLngPoint>>[];

    final ({double minLat, double maxLat, double minLng, double maxLng}) bbox =
        RouteParseHelpers.computeBoundingBox(
      polylines: polylines,
      waypoints: waypoints,
    );

    return ParsedRouteData(
      name: RouteParseHelpers.extractBaseRouteName(fileName),
      sourceFormat: RouteSourceFormat.csv,
      originalFileName: fileName,
      polylines: polylines,
      waypoints: waypoints,
      minLat: bbox.minLat,
      maxLat: bbox.maxLat,
      minLng: bbox.minLng,
      maxLng: bbox.maxLng,
    );
  }

  static ({String? explicitDelimiter, String body}) _extractSepDirective(
    String input,
  ) {
    final int firstNewline = input.indexOf('\n');
    final String firstLineRaw =
        firstNewline == -1 ? input : input.substring(0, firstNewline);
    final String firstLine = firstLineRaw.replaceAll('\r', '').trim();

    if (firstLine.toLowerCase().startsWith('sep=')) {
      final String sepToken = firstLine.substring(4);
      String? delimiter;
      if (sepToken == r'\t' || sepToken == '\t') {
        delimiter = '\t';
      } else if (sepToken == ',' || sepToken == ';') {
        delimiter = sepToken;
      }
      final String remaining =
          firstNewline == -1 ? '' : input.substring(firstNewline + 1);
      return (explicitDelimiter: delimiter, body: remaining);
    }

    return (explicitDelimiter: null, body: input);
  }

  /// Nhận diện dấu phân cách `,`, `;`, `\t` có tôn trọng chuỗi trích dẫn `"..."`.
  static String _detectDelimiterQuoteAware(String input) {
    const List<String> candidates = <String>[',', ';', '\t'];
    final List<String> lines = _extractSampleLinesQuoteAware(input, maxLines: 10);
    if (lines.isEmpty) return ',';

    String bestDelimiter = ',';
    double bestScore = -1.0;

    for (final String candidate in candidates) {
      final List<int> counts = lines
          .map((String line) => _countDelimiterOutsideQuotes(line, candidate))
          .toList();
      final int headerCount = counts.first;
      if (headerCount <= 0) continue;

      int consistentLines = 0;
      int totalCount = 0;
      for (final int c in counts) {
        totalCount += c;
        if (c == headerCount) {
          consistentLines++;
        }
      }

      final double consistencyRatio = consistentLines / counts.length;
      final double score =
          (consistencyRatio * 1000.0) + math.min(totalCount, 500);
      if (score > bestScore) {
        bestScore = score;
        bestDelimiter = candidate;
      }
    }

    return bestDelimiter;
  }

  static List<String> _extractSampleLinesQuoteAware(
    String input, {
    required int maxLines,
  }) {
    final List<String> result = <String>[];
    final StringBuffer current = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < input.length; i++) {
      final String ch = input[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < input.length && input[i + 1] == '"') {
          current.write('""');
          i++;
          continue;
        }
        inQuotes = !inQuotes;
        current.write(ch);
      } else if (!inQuotes && (ch == '\n' || ch == '\r')) {
        if (ch == '\r' && i + 1 < input.length && input[i + 1] == '\n') {
          i++;
        }
        final String line = current.toString();
        current.clear();
        if (line.trim().isNotEmpty) {
          result.add(line);
          if (result.length >= maxLines) break;
        }
      } else {
        current.write(ch);
      }
    }

    if (result.length < maxLines) {
      final String trailing = current.toString();
      if (trailing.trim().isNotEmpty) {
        result.add(trailing);
      }
    }
    return result;
  }

  static int _countDelimiterOutsideQuotes(String line, String delimiter) {
    int count = 0;
    bool inQuotes = false;
    for (int i = 0; i < line.length; i++) {
      final String ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          i++;
          continue;
        }
        inQuotes = !inQuotes;
      } else if (!inQuotes && ch == delimiter) {
        count++;
      }
    }
    return count;
  }

  static _CsvColumnMap _resolveColumns(List<String> rawHeaders) {
    int? latIndex;
    int? lngIndex;
    int? nameIndex;
    int? sttIndex;
    int? typeIndex;
    int? noteIndex;
    int? altIndex;

    for (int i = 0; i < rawHeaders.length; i++) {
      final String norm = _normalizeHeader(rawHeaders[i]);
      if (latIndex == null && _latHeaders.contains(norm)) {
        latIndex = i;
      } else if (lngIndex == null && _lngHeaders.contains(norm)) {
        lngIndex = i;
      } else if (nameIndex == null && _nameHeaders.contains(norm)) {
        nameIndex = i;
      } else if (sttIndex == null && _sttHeaders.contains(norm)) {
        sttIndex = i;
      } else if (typeIndex == null && _typeHeaders.contains(norm)) {
        typeIndex = i;
      } else if (noteIndex == null && _noteHeaders.contains(norm)) {
        noteIndex = i;
      } else if (altIndex == null && _altHeaders.contains(norm)) {
        altIndex = i;
      }
    }

    return _CsvColumnMap(
      latIndex: latIndex,
      lngIndex: lngIndex,
      nameIndex: nameIndex,
      sttIndex: sttIndex,
      typeIndex: typeIndex,
      noteIndex: noteIndex,
      altIndex: altIndex,
    );
  }

  static String _normalizeHeader(String raw) {
    final String folded = WaypointClassifier.foldVietnameseDiacritics(raw.trim());
    return folded.replaceAll(RegExp(r'[\s_-]+'), '');
  }

  static String _cellAt(List<dynamic> row, int? index) {
    if (index == null || index < 0 || index >= row.length) return '';
    return row[index].toString().trim();
  }
}

class _CsvColumnMap {
  const _CsvColumnMap({
    required this.latIndex,
    required this.lngIndex,
    required this.nameIndex,
    required this.sttIndex,
    required this.typeIndex,
    required this.noteIndex,
    required this.altIndex,
  });

  final int? latIndex;
  final int? lngIndex;
  final int? nameIndex;
  final int? sttIndex;
  final int? typeIndex;
  final int? noteIndex;
  final int? altIndex;
}

class _ParsedCsvRow {
  const _ParsedCsvRow({
    required this.originalIndex,
    required this.numericStt,
    required this.point,
    required this.name,
    required this.explicitType,
    required this.note,
  });

  final int originalIndex;
  final double? numericStt;
  final LatLngPoint point;
  final String? name;
  final String? explicitType;
  final String? note;
}
