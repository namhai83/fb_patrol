import 'dart:typed_data';

class MockUserAccount {
  const MockUserAccount({
    required this.technicianId,
    required this.email,
    required this.password,
    required this.name,
  });

  final String technicianId;
  final String email;
  final String password;
  final String name;
}

class MockAuthSession {
  const MockAuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
    required this.user,
  });

  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;
  final MockUserAccount user;
}

class StoredPhotoRecord {
  const StoredPhotoRecord({
    required this.id,
    required this.patrolId,
    required this.technicianId,
    required this.fileName,
    required this.fileSizeBytes,
    required this.fileSha256,
    required this.remoteStoragePath,
    required this.bytes,
    required this.metadata,
  });

  final String id;
  final String patrolId;
  final String technicianId;
  final String fileName;
  final int fileSizeBytes;
  final String fileSha256;
  final String remoteStoragePath;
  final Uint8List bytes;
  final Map<String, dynamic> metadata;
}

class ReceivedWebhookEvent {
  const ReceivedWebhookEvent({
    required this.patrolId,
    required this.webhookId,
    required this.signatureHeader,
    required this.payload,
    required this.receivedAt,
  });

  final String patrolId;
  final String? webhookId;
  final String signatureHeader;
  final Map<String, dynamic> payload;
  final DateTime receivedAt;
}
