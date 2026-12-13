import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Bộ dữ liệu mẫu (fixtures) cho tuyến cáp tham chiếu `.kml`, `.geojson`, `.csv`
/// bao gồm cả trường hợp hợp lệ, trường hợp biên (BOM, `;`, `\t`, `stt` số học,
/// đa hình học, 0 điểm mốc, 1 điểm) và trường hợp lỗi định dạng/tọa độ.
abstract final class RouteFixtures {
  static const String validKmlBasic = '''<?xml version="1.0" encoding="UTF-8"?>
<kml xmlns="http://www.opengis.net/kml/2.2">
  <Document>
    <name>TUYEN-Q1-09</name>
    <Placemark>
      <name>Tuyến cáp trục Quận 1</name>
      <LineString>
        <coordinates>
          106.700806,10.776889,12.0
          106.702100,10.778200,14.5
          106.704500,10.779800,11.0
        </coordinates>
      </LineString>
    </Placemark>
    <Placemark>
      <name>Cột 01</name>
      <description>Cột bê tông ly tâm 12m</description>
      <Point>
        <coordinates>106.700806,10.776889,12.0</coordinates>
      </Point>
    </Placemark>
    <Placemark>
      <name>MX-01</name>
      <description>Măng xông quang 24FO</description>
      <Point>
        <coordinates>106.702100,10.778200,14.5</coordinates>
      </Point>
    </Placemark>
    <Placemark>
      <name>Trạm Q1</name>
      <description>Trạm viễn thông trung tâm</description>
      <Point>
        <coordinates>106.704500,10.779800,11.0</coordinates>
      </Point>
    </Placemark>
    <Placemark>
      <name>Điểm rẽ nhánh</name>
      <description>Ngã ba đường Lê Lợi</description>
      <Point>
        <coordinates>106.703200,10.779000,10.0</coordinates>
      </Point>
    </Placemark>
  </Document>
</kml>''';

  static const String validKmlMultiGeometryNestedFolder =
      '''<?xml version="1.0" encoding="UTF-8"?>
<kml xmlns="http://www.opengis.net/kml/2.2">
  <Document>
    <name>TUYEN-HN-MULTI</name>
    <Folder>
      <name>Nhánh chính</name>
      <Folder>
        <name>Nhánh phụ</name>
        <Placemark>
          <name>Đoạn cáp ngầm</name>
          <MultiGeometry>
            <LineString>
              <coordinates>105.804817,21.028511,15.0 105.812000,21.031000,16.0</coordinates>
            </LineString>
            <LineString>
              <coordinates>105.812000,21.031000,16.0 105.820500,21.034200,14.0</coordinates>
            </LineString>
          </MultiGeometry>
        </Placemark>
        <Placemark>
          <name>Trạm Cầu Giấy</name>
          <description>Trạm chuyển tiếp</description>
          <Point>
            <coordinates>105.804817,21.028511,15.0</coordinates>
          </Point>
        </Placemark>
      </Folder>
    </Folder>
  </Document>
</kml>''';

  static const String validGeoJsonFeatureCollection = '''{
  "type": "FeatureCollection",
  "name": "TUYEN-GEO-01",
  "features": [
    {
      "type": "Feature",
      "properties": {"name": "Trục chính"},
      "geometry": {
        "type": "LineString",
        "coordinates": [
          [106.700806, 10.776889, 12.0],
          [106.702100, 10.778200, 13.0]
        ]
      }
    },
    {
      "type": "Feature",
      "properties": {"name": "Nhánh rẽ"},
      "geometry": {
        "type": "MultiLineString",
        "coordinates": [
          [
            [106.702100, 10.778200],
            [106.704500, 10.779800]
          ]
        ]
      }
    },
    {
      "type": "Feature",
      "properties": {"name": "Cột 10", "type": "pole", "note": "Cột góc"},
      "geometry": {
        "type": "Point",
        "coordinates": [106.700806, 10.776889]
      }
    },
    {
      "type": "Feature",
      "properties": {"name": "MX-10", "type": "splice_closure", "note": "Măng xông"},
      "geometry": {
        "type": "Point",
        "coordinates": [106.702100, 10.778200]
      }
    },
    {
      "type": "Feature",
      "properties": {"name": "Trạm Bến Thành", "type": "station", "note": "Trạm OLT"},
      "geometry": {
        "type": "Point",
        "coordinates": [106.704500, 10.779800]
      }
    }
  ]
}''';

  static const String validGeoJsonSingleFeature = '''{
  "type": "Feature",
  "properties": {"name": "Tuyến đơn lẻ"},
  "geometry": {
    "type": "LineString",
    "coordinates": [
      [106.660172, 10.762622],
      [106.665000, 10.765500]
    ]
  }
}''';

  static const String validGeoJsonSinglePointDegenerate = '''{
  "type": "FeatureCollection",
  "name": "TUYEN-1-DIEM",
  "features": [
    {
      "type": "Feature",
      "properties": {"name": "Cột duy nhất", "type": "pole"},
      "geometry": {
        "type": "Point",
        "coordinates": [106.700806, 10.776889]
      }
    }
  ]
}''';

  static const String validCsvWithNumericStt = '''lat,lng,stt,name,type,note
10.779800,106.704500,10,Trạm Q1,station,Trạm cuối tuyến
10.778200,106.702100,2,MX-01,splice_closure,Măng xông ngầm
10.776889,106.700806,1,Cột 01,pole,Cột xuất phát
''';

  static const String validCsvExcelBomSemicolonNoStt =
      '\uFEFFVĩ độ;Kinh độ;Tên;Loại;Ghi chú\n'
      '10.776889;106.700806;Cột A;Cột;Cột đầu\n'
      '10.778200;106.702100;MX-A;Măng xông;Hố ga 02\n'
      '10.779800;106.704500;Trạm A;Trạm;Trạm đích\n';

  static const String validCsvUppercaseHeadersNoStt =
      'LATITUDE;Lon;NAME;NOTE\n'
      '10.776889;106.700806;Cot 01;Ghi chu 1\n'
      '10.778200;106.702100;Cot 02;Ghi chu 2\n';

  static const String validCsvTabAliases =
      'vi_do\tkinh_do\tthu_tu\tten\tghi_chu\n'
      '10.778200\t106.702100\t2\tMX-01\tMăng xông\n'
      '10.776889\t106.700806\t1\tCột 01\tCột đầu\n';

  static const String validCsvPolylineOnlyZeroWaypoints = '''lat,lng,stt
10.776889,106.700806,1
10.778200,106.702100,2
10.779800,106.704500,3
''';

  static const String emptyContent = '';

  static const String malformedXml = '<kml><Document><Placemark><LineString>';

  static const String malformedJson = '{"type": "FeatureCollection", "features": [';

  static const String csvMissingLatLng = 'name,note\nCot 1,Ghi chu\n';

  static const String csvNonNumericLat = 'lat,lng,name\nabc,106.700806,Cot 1\n';

  static const String kmlOutOfRangeLat = '''<?xml version="1.0" encoding="UTF-8"?>
<kml xmlns="http://www.opengis.net/kml/2.2">
  <Document>
    <name>TUYEN-LOI-LAT</name>
    <Placemark>
      <LineString>
        <coordinates>106.700806,91.0,0 106.702100,10.778200,0</coordinates>
      </LineString>
    </Placemark>
  </Document>
</kml>''';

  static const String geoJsonOutOfRangeLatNeg = '''{
  "type": "FeatureCollection",
  "features": [
    {
      "type": "Feature",
      "geometry": {
        "type": "LineString",
        "coordinates": [[106.700806, -95.0], [106.702100, 10.778200]]
      }
    }
  ]
}''';

  static const String geoJsonOutOfRangeLng = '''{
  "type": "FeatureCollection",
  "features": [
    {
      "type": "Feature",
      "geometry": {
        "type": "LineString",
        "coordinates": [[181.0, 10.776889], [106.702100, 10.778200]]
      }
    }
  ]
}''';

  /// Ghi nội dung fixture UTF-8 (giữ nguyên BOM nếu có) ra tệp tạm trong [dir].
  static Future<File> writeTempFile(
    Directory dir,
    String fileName,
    String content,
  ) async {
    final File file = File(p.join(dir.path, fileName));
    await file.parent.create(recursive: true);
    await file.writeAsBytes(utf8.encode(content), flush: true);
    return file;
  }
}
