import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ludo_server/room_manager.dart';

class _WebSocketClientConnection implements ClientConnection {
  @override
  final String connectionId;
  final WebSocket socket;

  _WebSocketClientConnection(this.connectionId, this.socket);

  @override
  void sendJson(Map<String, dynamic> payload) {
    if (socket.readyState == WebSocket.open) {
      socket.add(jsonEncode(payload));
    }
  }
}

Future<void> main(List<String> args) async {
  final int port =
      int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
  final Directory? publicDir = _resolvePublicDirectory();
  final RoomManager manager = RoomManager();
  int nextConnId = 1;

  final Timer cleanupTimer = Timer.periodic(
    const Duration(minutes: 5),
    (_) => manager.pruneIdleRooms(),
  );

  final HttpServer server = await HttpServer.bind(
    InternetAddress.anyIPv4,
    port,
  );

  stdout.writeln(
    'Ludo multiplayer server listening on http://0.0.0.0:$port '
    '(ws path: /ws, static: ${publicDir?.path ?? "none"})',
  );

  ProcessSignal.sigint.watch().listen((_) async {
    cleanupTimer.cancel();
    manager.dispose();
    await server.close(force: true);
    exit(0);
  });

  await for (final HttpRequest request in server) {
    _addCorsHeaders(request.response);

    if (request.method == 'OPTIONS') {
      request.response.statusCode = HttpStatus.noContent;
      await request.response.close();
      continue;
    }

    final String path = request.uri.path;

    if (path == '/health') {
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({
        'ok': true,
        'rooms': manager.roomCount,
        'connections': manager.connectionCount,
      }));
      await request.response.close();
      continue;
    }

    if (path == '/ws' && WebSocketTransformer.isUpgradeRequest(request)) {
      final WebSocket socket = await WebSocketTransformer.upgrade(request);
      socket.pingInterval = const Duration(seconds: 25);
      final conn = _WebSocketClientConnection('conn_${nextConnId++}', socket);
      manager.registerConnection(conn);

      socket.listen(
        (dynamic data) {
          if (data is String) {
            manager.handleRawMessage(conn, data);
          }
        },
        onDone: () => manager.handleDisconnect(conn),
        onError: (_) => manager.handleDisconnect(conn),
      );
      continue;
    }

    if (publicDir != null) {
      await _serveStatic(request, publicDir);
    } else {
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType.text;
      request.response.write(
        'Ludo multiplayer WebSocket server is running. Connect via /ws.',
      );
      await request.response.close();
    }
  }
}

void _addCorsHeaders(HttpResponse response) {
  response.headers.set('Access-Control-Allow-Origin', '*');
  response.headers.set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  response.headers.set('Access-Control-Allow-Headers', 'Content-Type');
}

Directory? _resolvePublicDirectory() {
  final String? envDir = Platform.environment['PUBLIC_DIR'];
  final List<String> candidates = [
    if (envDir != null && envDir.trim().isNotEmpty) envDir.trim(),
    'public',
    'build/web',
    '../build/web',
  ];

  for (final candidate in candidates) {
    final dir = Directory(candidate);
    if (dir.existsSync() &&
        File('${dir.path}${Platform.pathSeparator}index.html').existsSync()) {
      return dir;
    }
  }
  return null;
}

Future<void> _serveStatic(HttpRequest request, Directory publicDir) async {
  String relPath = request.uri.path;
  if (relPath == '/' || relPath.isEmpty) {
    relPath = '/index.html';
  }

  // Prevent directory traversal.
  final normalized = Uri(path: relPath).normalizePath().path;
  final String sanitized =
      normalized.startsWith('/') ? normalized.substring(1) : normalized;
  if (sanitized.contains('..')) {
    request.response.statusCode = HttpStatus.forbidden;
    await request.response.close();
    return;
  }

  File file = File('${publicDir.path}${Platform.pathSeparator}$sanitized');
  if (!await file.exists()) {
    // SPA fallback for deep links like /?room=ABC123
    file = File('${publicDir.path}${Platform.pathSeparator}index.html');
  }

  if (!await file.exists()) {
    request.response.statusCode = HttpStatus.notFound;
    await request.response.close();
    return;
  }

  request.response.statusCode = HttpStatus.ok;
  request.response.headers.contentType = _contentTypeFor(file.path);
  await request.response.addStream(file.openRead());
  await request.response.close();
}

ContentType _contentTypeFor(String path) {
  final lower = path.toLowerCase();
  if (lower.endsWith('.html')) return ContentType.html;
  if (lower.endsWith('.js') || lower.endsWith('.mjs')) {
    return ContentType('application', 'javascript', charset: 'utf-8');
  }
  if (lower.endsWith('.css')) {
    return ContentType('text', 'css', charset: 'utf-8');
  }
  if (lower.endsWith('.json')) return ContentType.json;
  if (lower.endsWith('.png')) return ContentType('image', 'png');
  if (lower.endsWith('.svg')) return ContentType('image', 'svg+xml');
  if (lower.endsWith('.ico')) return ContentType('image', 'x-icon');
  if (lower.endsWith('.wasm')) return ContentType('application', 'wasm');
  if (lower.endsWith('.ttf')) return ContentType('font', 'ttf');
  if (lower.endsWith('.otf')) return ContentType('font', 'otf');
  if (lower.endsWith('.woff2')) return ContentType('font', 'woff2');
  return ContentType.binary;
}
