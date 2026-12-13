import 'dart:io';

import 'package:crypto/crypto.dart';

/// Tiện ích tính mã băm SHA-256 dạng chuỗi hex 64 ký tự chữ thường.
abstract final class Sha256Helper {
  static String sha256HexFromBytes(List<int> bytes) {
    return sha256.convert(bytes).toString().toLowerCase();
  }

  static Future<String> sha256HexFromFile(File file) async {
    final Digest digest = await sha256.bind(file.openRead()).first;
    return digest.toString().toLowerCase();
  }
}
