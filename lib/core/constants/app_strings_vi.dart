import 'tracking_defaults.dart';

/// Tập trung toàn bộ chuỗi giao diện, thông báo và hộp thoại 100% tiếng Việt.
abstract final class AppStringsVi {
  // ---------------------------------------------------------------------------
  // Ứng dụng & Khung nền tảng
  // ---------------------------------------------------------------------------
  static const String appName = 'FiberPatrol';
  static const String appTitle = 'FiberPatrol — Tuần tra cáp quang';
  static const String foundationReadyTitle =
      'Khung nền tảng FiberPatrol đã sẵn sàng';
  static const String foundationReadySubtitle =
      'Ứng dụng tuần tra cáp quang Offline-First (Android & iOS)';

  // ---------------------------------------------------------------------------
  // Thông báo Android Foreground Service (flutter_foreground_task)
  // ---------------------------------------------------------------------------
  static const String fgChannelId = TrackingDefaults.fgChannelId;
  static const String fgChannelName = 'Theo dõi GPS tuần tra cáp quang';
  static const String fgChannelDescription =
      'Thông báo duy trì định vị GPS chạy ngầm trong khi kỹ thuật viên tuần tra';

  static String fgTitleActive(String routeCode) =>
      'FiberPatrol — Đang tuần tra tuyến $routeCode';

  static String fgBodyActive(String formattedKm) =>
      'Đang ghi nhận tọa độ GPS chạy ngầm • Quãng đường: $formattedKm km';

  static String fgTitlePaused(String routeCode) =>
      'FiberPatrol — Đã tạm dừng tuần tra ($routeCode)';

  static const String fgBodyPaused =
      'Bấm "Tiếp tục" trong ứng dụng để ghi tọa độ trở lại';

  // ---------------------------------------------------------------------------
  // Tiêu đề 8 Màn hình Tiếng Việt
  // ---------------------------------------------------------------------------
  static const String screenLoginTitle = 'Đăng nhập';
  static const String screenHomeTitle = 'Tuần tra cáp quang';
  static const String screenActivePatrolTitle = 'Đang tuần tra';
  static const String screenCameraTitle = 'Chụp ảnh hiện trường';
  static const String screenPhotoManagerTitle = 'Quản lý ảnh & Đồng bộ';
  static const String screenSummaryTitle = 'Tổng hợp kết quả tuần tra';
  static const String screenSettingsTitle = 'Cài đặt';
  static const String screenHistoryTitle = 'Lịch sử tuần tra';

  // ---------------------------------------------------------------------------
  // Luồng A: Đăng nhập & Phiên ngoại tuyến
  // ---------------------------------------------------------------------------
  static const String emailLabel = 'Email kỹ thuật viên';
  static const String passwordLabel = 'Mật khẩu';
  static const String showPassword = 'Hiện mật khẩu';
  static const String hidePassword = 'Ẩn mật khẩu';
  static const String loginButton = 'Đăng nhập';
  static const String authenticating = 'Đang xác thực...';
  static const String noNetworkBadge = 'Không có kết nối mạng';
  static const String onlineBadge = 'Trực tuyến';
  static const String offlineBadge = 'Ngoại tuyến';
  static const String emailRequiredError = 'Vui lòng nhập email kỹ thuật viên.';
  static const String emailInvalidError = 'Địa chỉ email không hợp lệ.';
  static const String passwordRequiredError = 'Vui lòng nhập mật khẩu.';
  static const String invalidCredentialsError =
      'Email hoặc mật khẩu không chính xác.';
  static const String authNetworkError =
      'Không thể kết nối máy chủ xác thực. Vui lòng kiểm tra mạng và thử lại.';
  static const String supabaseNotConfiguredError =
      'Chưa cấu hình máy chủ Supabase Staging cho chế độ đăng nhập đám mây.';
  static const String directServerUrlInvalidError =
      'Địa chỉ máy chủ nội bộ (Base URL) chưa được cấu hình hợp lệ.';

  static String continueOfflineSession(String technicianName) =>
      'Tiếp tục phiên ngoại tuyến ($technicianName)';

  static const String sessionExpiredOfflineWarning =
      'Phiên đăng nhập đã hết hạn. Dữ liệu tuần tra hiện tại vẫn an toàn trên máy; vui lòng đăng nhập lại khi có mạng để đồng bộ.';

  static const String switchAccountBlockedWarning =
      'Còn dữ liệu tuần tra hoặc ảnh chưa đồng bộ của tài khoản hiện tại. Vui lòng đồng bộ xong trước khi đăng xuất để tránh gián đoạn bàn giao.';

  static const String logoutConfirmTitle = 'Xác nhận đăng xuất?';
  static const String logoutConfirmBody =
      'Bạn có chắc chắn muốn đăng xuất khỏi phiên kỹ thuật viên hiện tại không?';

  // ---------------------------------------------------------------------------
  // Luồng B: Nạp tuyến cáp tham chiếu & Bản đồ
  // ---------------------------------------------------------------------------
  static const String routeImportTitle = 'Nạp tuyến cáp tham chiếu (Tùy chọn)';
  static const String pickRouteFileButton =
      'Chọn file tuyến (.kml, .geojson, .csv)';
  static const String clearRouteButton = 'Xóa tuyến';
  static const String routeParseError =
      'Không thể đọc file tuyến cáp. Vui lòng kiểm tra đúng định dạng .kml, .geojson hoặc .csv có cột tọa độ hợp lệ (lat/lng).';

  static const String mapLegendReferenceRoute = 'Tuyến tham chiếu';
  static const String mapLegendPole = 'Cột';
  static const String mapLegendSplice = 'Măng xông';
  static const String mapLegendStation = 'Trạm';
  static const String mapLegendActualTrack = 'Lộ trình thực tế';
  static const String mapLegendPhotoPin = 'Vị trí ảnh';
  static const String recenterMapButton = 'Về vị trí hiện tại';

  // ---------------------------------------------------------------------------
  // Luồng C: Vòng đời Tuần tra & GPS chạy ngầm
  // ---------------------------------------------------------------------------
  static const String routeCodeFieldLabel = 'Mã tuyến / Tên đợt tuần tra';
  static const String initialNoteFieldLabel = 'Ghi chú ban đầu (tùy chọn)';
  static const String startPatrolButton = 'Bắt đầu tuần tra';
  static const String pausePatrolButton = 'Tạm dừng';
  static const String resumePatrolButton = 'Tiếp tục';
  static const String endPatrolButton = 'Kết thúc tuần tra';
  static const String gpsRecordingStatus = 'Đang ghi GPS';
  static const String gpsPausedStatus = 'Đang tạm dừng';
  static const String endPatrolDialogTitle = 'Kết thúc tuần tra?';
  static const String endPatrolDialogBody =
      'Quá trình ghi tọa độ GPS sẽ dừng lại và chuyển sang màn hình tổng hợp báo cáo.';

  // ---------------------------------------------------------------------------
  // Luồng D: Camera, Watermark & Đồng bộ ảnh
  // ---------------------------------------------------------------------------
  static const String zeroGpsFixWarning =
      'Chưa có tọa độ GPS hợp lệ — vui lòng chờ định vị hoặc bật vị trí cuối cùng';
  static const String capturePhotoButton = 'Chụp ảnh';
  static const String retakePhotoButton = 'Chụp lại';
  static const String savePhotoButton = 'Lưu ảnh';
  static const String photoNoteLabel = 'Ghi chú ảnh (tùy chọn)';
  static const String photoSyncAutoLabel = 'Đồng bộ tự động khi có mạng';
  static const String photoSyncManualLabel = 'Đồng bộ thủ công';
  static const String syncPhotosNowButton = 'Đồng bộ ảnh ngay';
  static const String photoStatusPending = 'Chờ đồng bộ';
  static const String photoStatusUploading = 'Đang tải lên';
  static const String photoStatusSynced = 'Đã đồng bộ';
  static const String photoStatusFailed = 'Lỗi đồng bộ';
  static const String photoStatusDeleted = 'Đã xóa khỏi máy';
  static const String originalPhotosKeptHint =
      'Ảnh gốc được giữ lại trên máy sau khi đồng bộ';
  static const String deleteSelectedPhotosButton = 'Xóa ảnh đã chọn khỏi máy';
  static const String deletePhotosDialogTitle = 'Xóa ảnh khỏi điện thoại?';

  static String deletePhotosDialogBody(int count) =>
      'Bạn đang xóa $count ảnh gốc khỏi bộ nhớ thiết bị. Dữ liệu đã đồng bộ lên máy chủ vẫn được giữ nguyên. Thao tác này không thể hoàn tác.';

  // ---------------------------------------------------------------------------
  // Luồng E: Tổng hợp, Báo cáo, Cài đặt & Lịch sử
  // ---------------------------------------------------------------------------
  static const String summaryNoteLabel = 'Ghi chú báo cáo tổng hợp';
  static const String submitReportButton = 'Gửi báo cáo tuần tra';
  static const String pendingPhotosDialogTitle = 'Còn ảnh chưa đồng bộ';
  static const String syncPhotosAndSubmitButton =
      'Đồng bộ ảnh & Gửi báo cáo';
  static const String offlineSubmitDialogTitle = 'Gửi báo cáo khi ngoại tuyến?';
  static const String offlineSubmitSavedNotice =
      'Không có kết nối mạng. Báo cáo tuần tra (cùng toàn bộ tọa độ GPS và ảnh chờ của phiên này) đã được lưu cục bộ và sẽ tự động tải lên, hoàn tất gửi khi thiết bị có sóng trở lại.';

  static const String adapterSupabaseLabel =
      'Supabase Staging (Cloud trung gian)';
  static const String adapterDirectLabel =
      'Server nội bộ trực tiếp (Direct REST)';
  static const String adapterSwitchBlockedTitle =
      'Không thể chuyển đổi máy chủ đồng bộ';
  static const String adapterSwitchBlockedBody =
      'Còn dữ liệu đang chờ/lỗi đồng bộ trong hàng đợi hoặc phiên đăng nhập hiện tại không khớp máy chủ đích. Vui lòng đồng bộ hết dữ liệu đang chờ, sau đó đăng xuất và đăng nhập lại vào máy chủ đích.';

  static const String testConnectionButton = 'Kiểm tra kết nối';
  static const String saveSettingsButton = 'Lưu cài đặt';
  static const String logoutButton = 'Đăng xuất';

  static const String historyStatusSubmitted = 'Đã gửi báo cáo';
  static const String historyStatusPendingSubmit = 'Chờ gửi báo cáo';
  static const String historyStatusActive = 'Đang tuần tra';
  static const String historyStatusEndedLocal = 'Đã kết thúc (chờ gửi)';
  static const String historyStatusSyncError = 'Lỗi đồng bộ';

  // ---------------------------------------------------------------------------
  // Đồng bộ & Điều hướng
  // ---------------------------------------------------------------------------
  static const String syncError400 =
      'Dữ liệu gửi đi không đúng định dạng. Vui lòng kiểm tra lại hoặc liên hệ kỹ thuật hệ thống.';
  static const String syncError401 =
      'Phiên đăng nhập đã hết hạn. Dữ liệu tuần tra hiện tại vẫn an toàn trên máy; vui lòng đăng nhập lại để tiếp tục đồng bộ.';
  static const String syncError409 =
      'Phiên tuần tra này đã được chốt trên máy chủ trước đó. Hệ thống đã đối chiếu và giữ an toàn dữ liệu trên máy.';
  static const String syncError413Photo =
      'Ảnh vượt quá dung lượng tối đa máy chủ cho phép. Không thể tải ảnh này lên.';
  static const String syncError422 =
      'Dữ liệu đối soát chưa hợp lệ hoặc ảnh bị lỗi toàn vẹn khi truyền tải. Vui lòng kiểm tra hàng đợi và thử đồng bộ lại.';
  static const String syncError500 =
      'Máy chủ nội bộ đang gặp sự cố tạm thời. Dữ liệu đã được lưu trên máy và sẽ tự động gửi lại sau.';
  static const String syncError503 =
      'Máy chủ đang bảo trì hoặc tạm thời quá tải. Ứng dụng sẽ tự động đồng bộ lại khi máy chủ sẵn sàng.';
  static const String syncErrorNetwork =
      'Mất kết nối mạng khi đồng bộ. Dữ liệu vẫn an toàn trên máy và sẽ tự động thử lại khi có sóng.';
  static const String syncErrorMissingPhotoFile =
      'Không tìm thấy tệp ảnh gốc trên thiết bị để tải lên.';
  static const String routeNotFoundTitle = 'Không tìm thấy trang yêu cầu';
  static const String routeBackHomeButton = 'Quay về trang chính';
  static const String routeBackLoginButton = 'Quay về đăng nhập';
  static const String m1ScaffoldNotice =
      'Khung màn hình đã sẵn sàng định tuyến (sẽ hoàn thiện chi tiết ở giai đoạn tiếp theo).';

  // ---------------------------------------------------------------------------
  // Nút chung
  // ---------------------------------------------------------------------------
  static const String cancel = 'Hủy';
  static const String close = 'Đóng';
  static const String understood = 'Đã hiểu';
  static const String keep = 'Giữ lại';
  static const String delete = 'Xóa ảnh';
  static const String confirmEnd = 'Kết thúc';
}
