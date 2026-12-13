import 'dart:isolate';
import 'dart:typed_data';

import '../../domain/entities/reference_route_entity.dart';
import '../../domain/entities/route_parse_exception.dart';
import '../../domain/services/i_route_file_parser.dart';
import 'csv_route_parser.dart';
import 'geojson_route_parser.dart';
import 'kml_route_parser.dart';
import 'route_parse_helpers.dart';

/// Điều phối phân tích tệp `.kml`, `.geojson`, `.csv` trong Background `Isolate.run`.
class RouteParserFactory implements IRouteFileParser {
  const RouteParserFactory();

  @override
  Future<ParsedRouteData> parseBytes({
    required String fileName,
    required List<int> bytes,
  }) {
    final RouteSourceFormat format = _requireSupportedFormat(fileName);
    final Uint8List byteCopy = Uint8List.fromList(bytes);
    return Isolate.run<ParsedRouteData>(
      () => _parseBytesInIsolate(
        fileName: fileName,
        format: format,
        bytes: byteCopy,
      ),
    );
  }

  @override
  Future<ParsedRouteData> parseContent({
    required String fileName,
    required String content,
  }) {
    final RouteSourceFormat format = _requireSupportedFormat(fileName);
    return Isolate.run<ParsedRouteData>(
      () => _parseContentInIsolate(
        fileName: fileName,
        format: format,
        content: content,
      ),
    );
  }

  static RouteSourceFormat _requireSupportedFormat(String fileName) {
    final RouteSourceFormat? format = RouteSourceFormat.fromFileName(fileName);
    if (format == null) {
      throw RouteParseException(
        messageVi:
            'Không thể đọc file tuyến cáp: định dạng tệp không được hỗ trợ (chỉ hỗ trợ .kml, .geojson, .csv).',
        technicalDetail: 'fileName=$fileName',
      );
    }
    return format;
  }

  static ParsedRouteData _parseBytesInIsolate({
    required String fileName,
    required RouteSourceFormat format,
    required Uint8List bytes,
  }) {
    final String content = RouteParseHelpers.decodeUtf8Strict(bytes);
    return _parseContentInIsolate(
      fileName: fileName,
      format: format,
      content: content,
    );
  }

  static ParsedRouteData _parseContentInIsolate({
    required String fileName,
    required RouteSourceFormat format,
    required String content,
  }) {
    switch (format) {
      case RouteSourceFormat.kml:
        return KmlRouteParser.parseSync(fileName: fileName, content: content);
      case RouteSourceFormat.geojson:
        return GeoJsonRouteParser.parseSync(
          fileName: fileName,
          content: content,
        );
      case RouteSourceFormat.csv:
        return CsvRouteParser.parseSync(fileName: fileName, content: content);
    }
  }
}
