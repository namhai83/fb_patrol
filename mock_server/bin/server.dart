import 'dart:io';

import 'package:mock_server/mock_server.dart';

Future<void> main(List<String> args) async {
  String host = '127.0.0.1';
  int port = 8080;
  String webhookSecret = 'whsec_sample_7f9a2b4c8d1e6f3a0b5c9d2e4f8a1b3c';

  for (int i = 0; i < args.length; i++) {
    final String arg = args[i];
    if (arg == '--host' && i + 1 < args.length) {
      host = args[++i];
    } else if (arg == '--port' && i + 1 < args.length) {
      port = int.parse(args[++i]);
    } else if (arg == '--webhook-secret' && i + 1 < args.length) {
      webhookSecret = args[++i];
    }
  }

  final MockDirectServer server = MockDirectServer(
    webhookSecret: webhookSecret,
  );
  await server.start(host: host, port: port);
  stdout.writeln(
    '[FiberPatrol MockServer] Listening at ${server.baseUrl} (API prefix ${server.apiV1BaseUrl})',
  );

  await ProcessSignal.sigint.watch().first;
  await server.stop();
}
