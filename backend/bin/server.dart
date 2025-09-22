import 'dart:io';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:inovabeing_backend/src/db.dart';
import 'package:inovabeing_backend/src/routes.dart';

Future<void> main() async {
  final ip = InternetAddress.anyIPv4;
  final port = int.tryParse(Platform.environment['PORT'] ?? '8080') ?? 8080;

  // Initialize DB
  final db = DatabaseService.fromEnv();
  await db.init();

  final router = Router();
  final api = ApiRoutes(db);
  router.mount('/api/', api.router);

  final handler = const Pipeline()
      .addMiddleware(logRequests())
      .addMiddleware(api.jwtMiddleware()) // protects endpoints by default, routes can opt-out
      .addHandler(router);

  final server = await io.serve(handler, ip, port);
  print('Server running on port ${server.port}');
}
