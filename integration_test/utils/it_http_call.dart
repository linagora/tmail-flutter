import 'dart:convert';
import 'dart:io';

/// The URL of a host-side helper, from a dart-define that must be set.
Uri itHelperUrl(String define, String value) {
  if (value.isEmpty) throw StateError('$define is not set');
  return Uri.parse(value);
}

/// One HTTP call to a host-side Drive IT helper (the fault gate, the IT agent).
Future<({int status, Object? json})> itHttpCall(
  Uri base,
  String method,
  String path, {
  Object? body,
  String? text,
  Map<String, String>? query,
  int expect = 200,
  Duration timeout = const Duration(seconds: 30),
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  try {
    final request = await client.openUrl(method, base.replace(path: path, queryParameters: query));
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    } else if (text != null) {
      // The agent reads Content-Length only, so the body must not go out chunked.
      final bytes = utf8.encode(text);
      request.headers
        ..contentType = ContentType.text
        ..contentLength = bytes.length;
      request.add(bytes);
    }
    final response = await request.close().timeout(timeout);
    final answer = await utf8.decodeStream(response).timeout(timeout);
    if (response.statusCode != expect) {
      throw HttpException('$path returned ${response.statusCode}: $answer');
    }
    return (status: response.statusCode, json: answer.isEmpty ? null : jsonDecode(answer));
  } finally {
    client.close(force: true);
  }
}
