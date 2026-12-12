import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

@JS('fetch')
external JSPromise<JSObject> _jsFetch(JSString url, JSObject init);

Stream<Map<String, dynamic>> postSseEvents({
  required Uri uri,
  required Map<String, String> headers,
  required Map<String, dynamic> body,
}) async* {
  final jsHeaders = JSObject();
  headers.forEach((key, value) {
    jsHeaders.setProperty(key.toJS, value.toJS);
  });

  final init = JSObject();
  init.setProperty('method'.toJS, 'POST'.toJS);
  init.setProperty('headers'.toJS, jsHeaders);
  init.setProperty('body'.toJS, json.encode(body).toJS);

  final response = await _jsFetch(uri.toString().toJS, init).toDart;
  final ok = (response.getProperty('ok'.toJS) as JSBoolean?)?.toDart ?? false;
  final status = (response.getProperty('status'.toJS) as JSNumber?)?.toDartInt ?? 500;
  if (!ok) {
    throw StateError('HTTP $status');
  }

  final responseBody = response.getProperty('body'.toJS) as JSObject?;
  if (responseBody == null) {
    throw StateError('Missing response body');
  }

  final reader = responseBody.callMethod('getReader'.toJS) as JSObject;
  final decoder = const Utf8Decoder(allowMalformed: true);
  var buffer = '';

  try {
    while (true) {
      final result = await (reader.callMethod('read'.toJS) as JSPromise<JSObject>).toDart;
      final done = (result.getProperty('done'.toJS) as JSBoolean?)?.toDart ?? true;
      if (done) break;
      final value = result.getProperty('value'.toJS) as JSUint8Array?;
      if (value == null) continue;
      final Uint8List bytes = value.toDart;
      buffer += decoder.convert(bytes);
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
    try {
      reader.callMethod('releaseLock'.toJS);
    } catch (_) {}
  }
}
