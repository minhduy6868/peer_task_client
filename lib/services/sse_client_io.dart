import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

Stream<Map<String, dynamic>> postSseEvents({
  required Uri uri,
  required Map<String, String> headers,
  required Map<String, dynamic> body,
}) async* {
  final client = http.Client();
  try {
    final request = http.Request('POST', uri)
      ..headers.addAll(headers)
      ..body = json.encode(body);
    final response = await client.send(request).timeout(const Duration(seconds: 125));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('HTTP ${response.statusCode}');
    }
    var buffer = '';
    await for (final chunk in response.stream.transform(utf8.decoder)) {
      buffer += chunk;
      int idx;
      while ((idx = buffer.indexOf('\n')) != -1) {
        final line = buffer.substring(0, idx).trim();
        buffer = buffer.substring(idx + 1);
        if (!line.startsWith('data:')) continue;
        final raw = line.substring(5).trim();
        if (raw.isEmpty) continue;
        try {
          final parsed = json.decode(raw);
          if (parsed is Map) {
            yield Map<String, dynamic>.from(parsed);
          }
        } catch (_) {}
      }
    }
  } finally {
    client.close();
  }
}
