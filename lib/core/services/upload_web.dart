import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:web/web.dart' as web;

Future<int> uploadBytes(
  Uri endpoint,
  Map<String, String> headers,
  Uint8List bytes,
  void Function(double) progress,
) {
  final completion = Completer<int>();
  final request = web.XMLHttpRequest();
  request.open('POST', endpoint.toString());
  request.timeout = 120000;
  headers.forEach((name, value) => request.setRequestHeader(name, value));
  request.upload.onprogress = ((web.ProgressEvent event) {
    if (event.lengthComputable && event.total > 0) {
      progress(event.loaded / event.total);
    }
  }).toJS;
  request.onload = ((web.Event _) => completion.complete(request.status)).toJS;
  request.onerror = ((web.Event _) => completion.completeError(
    const StorageException(
      'No se pudo conectar con Storage. Revisa la conexión.',
    ),
  )).toJS;
  request.ontimeout = ((web.Event _) => completion.completeError(
    const StorageException('La subida tardó demasiado. Vuelve a intentarlo.'),
  )).toJS;
  request.send(bytes.toJS);
  return completion.future;
}
