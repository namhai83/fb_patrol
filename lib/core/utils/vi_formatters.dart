/// Tiện ích định dạng ngày giờ, quãng đường và thời lượng theo chuẩn tiếng Việt.
abstract final class ViFormatters {
  /// Định dạng `DateTime` (local) thành `dd/MM/yyyy HH:mm:ss`.
  static String formatDateTime(DateTime dt) {
    final DateTime local = dt.toLocal();
    final String d = local.day.toString().padLeft(2, '0');
    final String m = local.month.toString().padLeft(2, '0');
    final String y = local.year.toString().padLeft(4, '0');
    final String hh = local.hour.toString().padLeft(2, '0');
    final String mm = local.minute.toString().padLeft(2, '0');
    final String ss = local.second.toString().padLeft(2, '0');
    return '$d/$m/$y $hh:$mm:$ss';
  }

  /// Định dạng chuỗi ISO-8601 UTC sang `dd/MM/yyyy HH:mm:ss` (giờ địa phương).
  static String formatIsoString(String? iso) {
    if (iso == null || iso.trim().isEmpty) return '--/--/---- --:--:--';
    final DateTime? parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    return formatDateTime(parsed);
  }

  /// Định dạng quãng đường (m hoặc km) cho giao diện tiếng Việt.
  static String formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.toStringAsFixed(0)} m';
    }
    return '${(meters / 1000).toStringAsFixed(2)} km';
  }

  /// Định dạng số km thuần (ví dụ `1.25`) cho thông báo foreground service.
  static String formatKmNumber(double meters) {
    return (meters / 1000).toStringAsFixed(2);
  }

  /// Định dạng thời lượng từ giây sang `HH:mm:ss`.
  static String formatDuration(int totalSeconds) {
    final int clamped = totalSeconds < 0 ? 0 : totalSeconds;
    final int hours = clamped ~/ 3600;
    final int minutes = (clamped % 3600) ~/ 60;
    final int seconds = clamped % 60;
    final String h = hours.toString().padLeft(2, '0');
    final String m = minutes.toString().padLeft(2, '0');
    final String s = seconds.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  /// Định dạng độ chính xác GPS (mét).
  static String formatAccuracy(double? accuracyMeters) {
    if (accuracyMeters == null) return 'Chưa có';
    return '±${accuracyMeters.toStringAsFixed(1)} m';
  }

  /// Định dạng tốc độ từ m/s sang km/h.
  static String formatSpeedKmh(double? speedMps) {
    if (speedMps == null || speedMps < 0) return '0.0 km/h';
    return '${(speedMps * 3.6).toStringAsFixed(1)} km/h';
  }
}
