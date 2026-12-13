import 'dart:convert';
import 'dart:io';

import 'package:fiber_patrol/core/utils/sha256_helper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('Sha256Helper khớp chuẩn NIST cho bytes và File stream', () async {
    expect(
      Sha256Helper.sha256HexFromBytes(const <int>[]),
      'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    );
    expect(
      Sha256Helper.sha256HexFromBytes(utf8.encode('abc')),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );

    final Directory tempDir = await Directory.systemTemp.createTemp(
      'fiber_patrol_sha_test_',
    );
    addTearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final File file = File(p.join(tempDir.path, 'sample.bin'));
    final List<int> payload = utf8.encode('FiberPatrol-SHA256-Verify');
    await file.writeAsBytes(payload, flush: true);

    final String fromFile = await Sha256Helper.sha256HexFromFile(file);
    final String fromBytes = Sha256Helper.sha256HexFromBytes(payload);
    expect(fromFile, fromBytes);
    expect(fromFile.length, 64);
    expect(fromFile, fromFile.toLowerCase());
  });
}
