import '../entities/reference_waypoint_entity.dart';

/// Bộ phân loại điểm mốc tuyến cáp quang hỗ trợ tiếng Việt (có dấu/không dấu) và tiếng Anh.
abstract final class WaypointClassifier {
  static const Map<String, String> _diacriticMap = <String, String>{
    'à': 'a',
    'á': 'a',
    'ả': 'a',
    'ã': 'a',
    'ạ': 'a',
    'ă': 'a',
    'ằ': 'a',
    'ắ': 'a',
    'ẳ': 'a',
    'ẵ': 'a',
    'ặ': 'a',
    'â': 'a',
    'ầ': 'a',
    'ấ': 'a',
    'ẩ': 'a',
    'ẫ': 'a',
    'ậ': 'a',
    'đ': 'd',
    'è': 'e',
    'é': 'e',
    'ẻ': 'e',
    'ẽ': 'e',
    'ẹ': 'e',
    'ê': 'e',
    'ề': 'e',
    'ế': 'e',
    'ể': 'e',
    'ễ': 'e',
    'ệ': 'e',
    'ì': 'i',
    'í': 'i',
    'ỉ': 'i',
    'ĩ': 'i',
    'ị': 'i',
    'ò': 'o',
    'ó': 'o',
    'ỏ': 'o',
    'õ': 'o',
    'ọ': 'o',
    'ô': 'o',
    'ồ': 'o',
    'ố': 'o',
    'ổ': 'o',
    'ỗ': 'o',
    'ộ': 'o',
    'ơ': 'o',
    'ờ': 'o',
    'ớ': 'o',
    'ở': 'o',
    'ỡ': 'o',
    'ợ': 'o',
    'ù': 'u',
    'ú': 'u',
    'ủ': 'u',
    'ũ': 'u',
    'ụ': 'u',
    'ư': 'u',
    'ừ': 'u',
    'ứ': 'u',
    'ử': 'u',
    'ữ': 'u',
    'ự': 'u',
    'ỳ': 'y',
    'ý': 'y',
    'ỷ': 'y',
    'ỹ': 'y',
    'ỵ': 'y',
  };

  static final RegExp _splicePattern = RegExp(
    r'(^|[^a-z0-9])(mang[\s_-]*xong|splice([_-]*closure)?|mx)(?=$|[^a-z0-9])',
  );
  static final RegExp _stationPattern = RegExp(
    r'(^|[^a-z0-9])(tram|station|pop)(?=$|[^a-z0-9])',
  );
  static final RegExp _polePattern = RegExp(
    r'(^|[^a-z0-9])(cot|tru|pole)(?=$|[^a-z0-9])',
  );

  /// Gấp dấu tiếng Việt về dạng ASCII thường để so khớp ổn định.
  static String foldVietnameseDiacritics(String input) {
    final String lower = input.toLowerCase();
    final StringBuffer buffer = StringBuffer();
    for (final int rune in lower.runes) {
      final String ch = String.fromCharCode(rune);
      buffer.write(_diacriticMap[ch] ?? ch);
    }
    return buffer.toString();
  }

  /// Phân loại điểm mốc theo thứ tự ưu tiên: [explicitType] -> [name] -> [description] -> [styleUrl].
  static WaypointType classify({
    String? explicitType,
    String? name,
    String? description,
    String? styleUrl,
  }) {
    final List<String?> candidates = <String?>[
      explicitType,
      name,
      description,
      styleUrl,
    ];

    for (final String? raw in candidates) {
      if (raw == null || raw.trim().isEmpty) continue;
      final WaypointType? matched = _matchSingleField(raw);
      if (matched != null) {
        return matched;
      }
    }

    return WaypointType.waypoint;
  }

  static WaypointType? _matchSingleField(String raw) {
    final String folded = foldVietnameseDiacritics(raw.trim());
    if (_splicePattern.hasMatch(folded)) {
      return WaypointType.spliceClosure;
    }
    if (_stationPattern.hasMatch(folded)) {
      return WaypointType.station;
    }
    if (_polePattern.hasMatch(folded)) {
      return WaypointType.pole;
    }
    return null;
  }
}
