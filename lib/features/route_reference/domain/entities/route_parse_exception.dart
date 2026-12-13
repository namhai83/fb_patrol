/// Ngoại lệ nghiệp vụ khi đọc hoặc xác thực tệp tuyến cáp tham chiếu.
///
/// Mọi [messageVi] đều bắt đầu bằng tiền tố chuẩn `'Không thể đọc file tuyến cáp'`.
class RouteParseException implements Exception {
  static const String messagePrefixVi = 'Không thể đọc file tuyến cáp';

  RouteParseException({
    required String messageVi,
    this.technicalDetail,
  }) : messageVi = messageVi.startsWith(messagePrefixVi)
            ? messageVi
            : '$messagePrefixVi: $messageVi';

  final String messageVi;
  final String? technicalDetail;

  @override
  String toString() =>
      'RouteParseException(messageVi: $messageVi, technicalDetail: $technicalDetail)';
}
