import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'upload_native.dart' if (dart.library.js_interop) 'upload_web.dart';

typedef RowData = Map<String, dynamic>;
const backendUrl = String.fromEnvironment('SUPABASE_URL');
const publishableKey = String.fromEnvironment('SUPABASE_KEY');
String get authRedirect =>
    kIsWeb ? Uri.base.resolve('./').toString() : 'viajeencomun://auth/callback';
const documentBucket = 'trip-documents';
const tripCoverBucket = 'trip-covers';
const sessionExpiredMessage = 'Tu sesión ha caducado. Vuelve a iniciar sesión.';
const sessionMissingMessage =
    'No se pudo recuperar tu sesión. Vuelve a iniciar sesión.';

String newOperationId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

class Backend {
  const Backend();

  SupabaseClient get client => Supabase.instance.client;
  bool get preview => false;
  String get user => client.auth.currentUser!.id;
  String? get userEmail => client.auth.currentUser?.email;

  Future<String> profileName() async {
    final row = await client
        .from('profiles')
        .select('display_name')
        .eq('id', user)
        .single();
    return row['display_name'] as String;
  }

  Future<dynamic> rpc(String name, RowData parameters) =>
      client.rpc<dynamic>(name, params: parameters);

  Future<List<RowData>> trips() async {
    final rows = await client
        .from('trip_members')
        .select('role,trips!inner(*)')
        .eq('user_id', user)
        .order('start_date', referencedTable: 'trips');
    final trips = rows
        .map(
          (row) => <String, dynamic>{
            ...row['trips'] as RowData,
            'role': row['role'],
          },
        )
        .toList();
    trips.sort(
      (a, b) =>
          (a['start_date'] as String).compareTo(b['start_date'] as String),
    );
    return trips;
  }

  Future<RowData> trip(String id) async {
    final row = await client
        .from('trip_members')
        .select('role,trips!inner(*)')
        .eq('user_id', user)
        .eq('trip_id', id)
        .single();
    return {...row['trips'] as RowData, 'role': row['role']};
  }

  Future<List<RowData>> members(String id) => client
      .from('trip_members')
      .select('user_id,role,profiles!inner(display_name)')
      .eq('trip_id', id)
      .order('joined_at');

  Future<List<RowData>> invites(String id) => client
      .from('trip_invitations')
      .select('id,email,role,expires_at,revoked_at,used_at')
      .eq('trip_id', id)
      .order('expires_at', ascending: false);

  Future<List<RowData>> activities(String id) => client
      .from('activities')
      .select()
      .eq('trip_id', id)
      .order('date')
      .order('start_time');

  Future<List<RowData>> expenses(String id) => client
      .from('expenses')
      .select('*,expense_splits(user_id,amount_cents,position)')
      .eq('trip_id', id)
      .order('date', ascending: false);

  Future<List<RowData>> documents(String id) => client
      .from('trip_documents')
      .select()
      .eq('trip_id', id)
      .order('created_at', ascending: false);

  String documentPath(String trip, String extension) =>
      '$trip/$user/${newOperationId()}.$extension';

  String tripCoverPath(String extension) =>
      '$user/${newOperationId()}.$extension';

  Future<void> uploadTripCover(
    String path,
    Uint8List bytes,
    String mime,
  ) async {
    final bucket = client.storage.from(tripCoverBucket);
    try {
      await bucket.uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(contentType: mime),
      );
    } catch (_) {
      // The upload can succeed even if its response is lost.
      if (!await bucket.exists(path)) rethrow;
    }
  }

  Future<String> tripCoverUrl(String path) =>
      client.storage.from(tripCoverBucket).createSignedUrl(path, 60);

  Future<void> cleanTripCovers(List<String> paths) async {
    await client.storage.from(tripCoverBucket).remove(paths);
  }

  Future<void> upload(
    String path,
    Uint8List bytes,
    String mime,
    void Function(double) progress,
  ) async {
    final session = client.auth.currentSession;
    if (session == null) {
      throw const AuthException(
        sessionExpiredMessage,
        code: 'session_not_found',
      );
    }
    final endpoint = Uri.parse(backendUrl)
        .resolve('/storage/v1/object/$documentBucket/$path');
    final status = await uploadBytes(
      endpoint,
      {
        'apikey': publishableKey,
        'Authorization': 'Bearer ${session.accessToken}',
        'Content-Type': mime,
      },
      bytes,
      (value) => progress(value * .95),
    );
    if (status == 401) {
      throw const AuthException(
        sessionExpiredMessage,
        code: 'session_not_found',
      );
    }
    if (status < 200 || status >= 300) {
      throw StorageException('No se pudo subir el archivo ($status).');
    }
  }

  Future<void> removeFile(String path) async {
    await client.storage.from(documentBucket).remove([path]);
  }
}

bool expiredSession(Object error) => switch (error) {
  PostgrestException(code: 'PGRST301' || 'PGRST303') => true,
  AuthException(
    code: 'session_expired' ||
        'session_missing' ||
        'session_not_found' ||
        'refresh_token_not_found',
  ) =>
    true,
  StorageException(statusCode: '401') => true,
  _ => false,
};

String errorText(Object error) => switch (error) {
  AuthException(code: 'session_missing') => sessionMissingMessage,
  _ when expiredSession(error) => sessionExpiredMessage,
  AuthException() => switch (error.code) {
    'invalid_credentials' => 'El correo o la contraseña son incorrectos.',
    'email_not_confirmed' => 'Confirma tu correo antes de iniciar sesión.',
    'weak_password' => 'Elige una contraseña más segura.',
    'otp_expired' => 'El enlace ha caducado o ya se ha utilizado. Si ya confirmaste tu correo, inicia sesión.',
    'bad_code_verifier' || 'flow_state_not_found' || 'flow_state_expired' => 'No se abrió la sesión automáticamente. Si ya confirmaste tu correo, inicia sesión. Para recuperar la contraseña, solicita otro enlace en este navegador.',
    _ =>
      error.message.contains('Code verifier could not be found')
          ? 'Abre el enlace en el navegador donde lo solicitaste. Si ya confirmaste tu correo, inicia sesión con tu contraseña.'
          : error.message,
  },
  PostgrestException(code: '23503') =>
    'El pagador y los participantes deben pertenecer al viaje.',
  PostgrestException(code: '23505') =>
    'Hay datos duplicados. Recarga e inténtalo de nuevo.',
  PostgrestException(code: '42501') => error.message,
  PostgrestException() => error.message,
  StorageException() => error.message,
  SocketException() => 'Sin conexión. Comprueba la red y vuelve a intentarlo.',
  _ => 'No se pudo completar la operación. Vuelve a intentarlo.',
};
