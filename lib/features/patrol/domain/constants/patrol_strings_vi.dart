/// Chuỗi thông báo, lỗi nghiệp vụ và định dạng tiếng Việt nội bộ cho tính năng Tuần tra (Pure Dart).
abstract final class PatrolStringsVi {
  static const String recoveredActivePatrolNotice =
      'Đã khôi phục phiên tuần tra chưa kết thúc';

  static const String routeCodeRequiredError =
      'Vui lòng nhập mã tuyến hoặc tên đợt tuần tra trước khi bắt đầu.';

  static const String technicianNotAuthenticatedError =
      'Chưa có phiên kỹ thuật viên đang hoạt động. Vui lòng đăng nhập lại.';

  static const String activePatrolAlreadyExistsError =
      'Đang có một phiên tuần tra chưa kết thúc. Vui lòng tiếp tục hoặc kết thúc phiên hiện tại.';

  static const String patrolNotFoundError =
      'Không tìm thấy phiên tuần tra được yêu cầu.';

  static const String invalidLifecycleTransitionError =
      'Trạng thái phiên tuần tra hiện tại không cho phép thực hiện thao tác này.';

  static const String locationServiceDisabledError =
      'Dịch vụ định vị GPS đang tắt. Vui lòng bật GPS trên thiết bị để bắt đầu tuần tra.';

  static const String locationPermissionDeniedError =
      'Ứng dụng chưa được cấp quyền truy cập vị trí GPS. Vui lòng cấp quyền để tiếp tục.';

  static const String locationPermissionDeniedForeverError =
      'Quyền vị trí GPS đã bị từ chối vĩnh viễn. Vui lòng mở Cài đặt ứng dụng để cấp lại quyền vị trí.';

  static const String foregroundServiceStartFailedError =
      'Không thể khởi chạy dịch vụ ghi nhận GPS chạy ngầm. Vui lòng thử lại.';

  static const String invalidGpsSampleError =
      'Tín hiệu GPS không hợp lệ hoặc độ chính xác không đạt.';

  /// Định dạng quãng đường mét sang km theo chuẩn số thập phân tiếng Việt (`"1,25"`).
  static String formatKmVi(double meters) {
    final double safeMeters = meters.isFinite && meters > 0.0 ? meters : 0.0;
    return (safeMeters / 1000.0).toStringAsFixed(2).replaceAll('.', ',');
  }

  /// Sinh tên đợt tuần tra mặc định nếu người dùng không nhập riêng.
  static String defaultPatrolName(String routeCode) =>
      'Tuần tra tuyến ${routeCode.trim()}';
}
