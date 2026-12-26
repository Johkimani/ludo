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
  final int port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
  final Directory? publicDir = _resolvePublicDirectory();
  final RoomManager manager = RoomManager();
  final Map<String, List<DateTime>> turnRequestsByIp = {};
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
      request.response.write(
        jsonEncode({
          'ok': true,
          'rooms': manager.roomCount,
          'connections': manager.connectionCount,
        }),
      );
      await request.response.close();
      continue;
    }

    if (path == '/turn-credentials') {
      if (request.method != 'GET') {
        request.response.statusCode = HttpStatus.methodNotAllowed;
        await request.response.close();
        continue;
      }
      await _serveTurnCredentials(request, turnRequestsByIp);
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

Future<void> _serveTurnCredentials(
  HttpRequest request,
  Map<String, List<DateTime>> requestsByIp,
) async {
  final HttpResponse response = request.response;
  response.headers.contentType = ContentType.json;
  response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');

  final String? keyId = Platform.environment['CF_TURN_KEY_ID'];
  final String? keySecret = Platform.environment['CF_TURN_KEY_SECRET'];
  if (keyId == null ||
      keyId.trim().isEmpty ||
      keySecret == null ||
      keySecret.trim().isEmpty) {
    response.statusCode = HttpStatus.serviceUnavailable;
    response.write(jsonEncode({'error': 'TURN is not configured.'}));
    await response.close();
    return;
  }

  final String forwarded = request.headers.value('x-forwarded-for') ?? '';
  final String clientIp = forwarded.split(',').first.trim().isNotEmpty
      ? forwarded.split(',').first.trim()
      : request.connectionInfo?.remoteAddress.address ?? 'unknown';
  final DateTime now = DateTime.now().toUtc();
  final List<DateTime> recent = (requestsByIp[clientIp] ?? <DateTime>[])
      .where((time) => now.difference(time) < const Duration(minutes: 1))
      .toList();
  if (recent.length >= 8) {
    response.statusCode = HttpStatus.tooManyRequests;
    response.write(
      jsonEncode({
        'error': 'Please wait before requesting call credentials again.',
      }),
    );
    await response.close();
    return;
  }
  recent.add(now);
  requestsByIp[clientIp] = recent;

  final HttpClient client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 8);
  try {
    final Uri uri = Uri.https(
      'rtc.live.cloudflare.com',
      '/v1/turn/keys/${Uri.encodeComponent(keyId.trim())}/credentials/generate-ice-servers',
    );
    final HttpClientRequest upstream = await client.postUrl(uri);
    upstream.headers.set(
      HttpHeaders.authorizationHeader,
      'Bearer ${keySecret.trim()}',
    );
    upstream.headers.contentType = ContentType.json;
    upstream.write(jsonEncode({'ttl': 14400}));
    final HttpClientResponse upstreamResponse = await upstream.close().timeout(
      const Duration(seconds: 12),
    );
    final String body = await utf8.decoder.bind(upstreamResponse).join();
    if (upstreamResponse.statusCode < 200 ||
        upstreamResponse.statusCode >= 300) {
      stdout.writeln(
        'Cloudflare TURN credential request failed: ${upstreamResponse.statusCode}',
      );
      response.statusCode = HttpStatus.badGateway;
      response.write(
        jsonEncode({'error': 'Unable to obtain TURN credentials.'}),
      );
    } else {
      response.statusCode = HttpStatus.ok;
      response.write(body);
    }
  } catch (error) {
    stdout.writeln('Cloudflare TURN credential request failed: $error');
    response.statusCode = HttpStatus.badGateway;
    response.write(jsonEncode({'error': 'Unable to obtain TURN credentials.'}));
  } finally {
    client.close(force: true);
    await response.close();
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
  final String sanitized = normalized.startsWith('/')
      ? normalized.substring(1)
      : normalized;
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
  request.response.headers.set(
    HttpHeaders.cacheControlHeader,
    _cacheControlFor(file.path),
  );
  await request.response.addStream(file.openRead());
  await request.response.close();
}

String _cacheControlFor(String path) {
  final lower = path.toLowerCase();
  if (lower.endsWith('.html') ||
      lower.endsWith('.js') ||
      lower.endsWith('.mjs') ||
      lower.endsWith('.json') ||
      lower.endsWith('.otf') ||
      lower.endsWith('.ttf') ||
      lower.endsWith('.woff2')) {
    return 'no-cache, must-revalidate';
  }
  return 'public, max-age=3600';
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
