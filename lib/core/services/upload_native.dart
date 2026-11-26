import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

Future<int> uploadBytes(
  Uri endpoint,
  Map<String, String> headers,
  Uint8List bytes,
  void Function(double) progress,
) async {
  final transport = HttpClient()
    ..connectionTimeout = const Duration(seconds: 20);
  try {
    final request = await transport.postUrl(endpoint);
    headers.forEach(request.headers.set);
    request.contentLength = bytes.length;
    for (var offset = 0; offset < bytes.length;) {
      final end = min(offset + 65536, bytes.length);
      request.add(Uint8List.sublistView(bytes, offset, end));
      await request.flush().timeout(const Duration(seconds: 30));
      offset = end;
      progress(offset / bytes.length);
    }
    final response = await request.close().timeout(const Duration(seconds: 30));
    await response.drain<void>().timeout(const Duration(seconds: 30));
    return response.statusCode;
  } finally {
    transport.close(force: true);
  }
}
