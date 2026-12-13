import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:mime/mime.dart';

class ParsedMultipartData {
  const ParsedMultipartData({
    required this.parts,
  });

  final Map<String, ParsedMultipartPart> parts;
}

class ParsedMultipartPart {
  const ParsedMultipartPart({
    required this.name,
    required this.bytes,
    this.filename,
    this.contentType,
  });

  final String name;
  final Uint8List bytes;
  final String? filename;
  final String? contentType;

  String get utf8String => utf8.decode(bytes);
}

String? extractMultipartBoundary(String? contentTypeHeader) {
  if (contentTypeHeader == null) return null;
  final List<String> segments = contentTypeHeader.split(';');
  for (final String seg in segments) {
    final String trimmed = seg.trim();
    if (trimmed.toLowerCase().startsWith('boundary=')) {
      String value = trimmed.substring('boundary='.length).trim();
      if (value.startsWith('"') && value.endsWith('"') && value.length >= 2) {
        value = value.substring(1, value.length - 1);
      }
      return value.isEmpty ? null : value;
    }
  }
  return null;
}

Future<ParsedMultipartData> parseMultipartBody({
  required Uint8List bodyBytes,
  required String boundary,
}) {
  final Stream<List<int>> stream = Stream<List<int>>.value(bodyBytes);
  final MimeMultipartTransformer transformer = MimeMultipartTransformer(boundary);
  final Map<String, ParsedMultipartPart> parts = <String, ParsedMultipartPart>{};
  final Completer<ParsedMultipartData> completer =
      Completer<ParsedMultipartData>();
  final Set<StreamSubscription<List<int>>> partSubs =
      <StreamSubscription<List<int>>>{};

  StreamSubscription<MimeMultipart>? outerSub;
  bool outerDone = false;

  Future<void> cancelAllSubscriptions() async {
    final StreamSubscription<MimeMultipart>? currentOuter = outerSub;
    outerSub = null;
    if (currentOuter != null) {
      await currentOuter.cancel();
    }
    final List<StreamSubscription<List<int>>> currentParts =
        partSubs.toList(growable: false);
    partSubs.clear();
    for (final StreamSubscription<List<int>> sub in currentParts) {
      await sub.cancel();
    }
  }

  void fail(Object error, [StackTrace? stackTrace]) {
    if (completer.isCompleted) return;
    completer.completeError(error, stackTrace);
    unawaited(cancelAllSubscriptions());
  }

  void tryComplete() {
    if (!completer.isCompleted && outerDone && partSubs.isEmpty) {
      completer.complete(ParsedMultipartData(parts: parts));
    }
  }

  outerSub = transformer.bind(stream).listen(
    (MimeMultipart part) {
      if (completer.isCompleted) return;
      final String? disposition = part.headers['content-disposition'];
      final String? name = _extractHeaderParam(disposition, 'name');
      final String? filename = _extractHeaderParam(disposition, 'filename');
      final bool keepPart = name != null && name.isNotEmpty;
      final BytesBuilder? builder =
          keepPart ? BytesBuilder(copy: false) : null;

      bool partDone = false;
      late final StreamSubscription<List<int>> partSub;
      partSub = part.listen(
        (List<int> chunk) {
          builder?.add(chunk);
        },
        onError: (Object error, StackTrace stackTrace) {
          partDone = true;
          partSubs.remove(partSub);
          fail(error, stackTrace);
        },
        onDone: () {
          partDone = true;
          partSubs.remove(partSub);
          if (keepPart && builder != null) {
            parts[name] = ParsedMultipartPart(
              name: name,
              bytes: builder.takeBytes(),
              filename: filename,
              contentType: part.headers['content-type'],
            );
          }
          tryComplete();
        },
        cancelOnError: true,
      );
      if (!partDone && !completer.isCompleted) {
        partSubs.add(partSub);
      }
    },
    onError: (Object error, StackTrace stackTrace) {
      fail(error, stackTrace);
    },
    onDone: () {
      outerDone = true;
      if (partSubs.isEmpty) {
        tryComplete();
        return;
      }
      // Allow any synchronously-closed inner part's queued onDone microtask
      // to flush before failing on an unclosed active part.
      Timer.run(() {
        if (completer.isCompleted) return;
        if (partSubs.isNotEmpty) {
          fail(const FormatException('Truncated multipart part'));
        } else {
          tryComplete();
        }
      });
    },
    cancelOnError: true,
  );

  return completer.future;
}

String? _extractHeaderParam(String? headerValue, String paramName) {
  if (headerValue == null) return null;
  final RegExp regex = RegExp(
    '(?:^|;)\\s*${RegExp.escape(paramName)}\\s*=\\s*(?:"([^"]*)"|([^;\\s]*))',
    caseSensitive: false,
  );
  final Match? match = regex.firstMatch(headerValue);
  if (match == null) return null;
  return match.group(1) ?? match.group(2);
}
