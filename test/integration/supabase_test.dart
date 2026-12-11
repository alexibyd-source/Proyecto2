import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:viaje_en_comun/core/services/backend.dart'
    show newOperationId, tripCoverBucket;

const bucket = 'trip-documents';
const demoPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4nGNgAAIAAAUAAen63NgAAAAASUVORK5CYII=';

void main() {
  final env = Platform.environment;
  final ready = ['SUPABASE_URL', 'SUPABASE_KEY', 'DEMO_PASSWORD']
      .every((key) => env[key]?.isNotEmpty == true);

  test(
      'Supabase real: aceptación concurrente, agenda, permisos, gastos, privacidad y archivo',
      () async {
    Future<SupabaseClient> session(String name) async {
      final client = SupabaseClient(env['SUPABASE_URL']!, env['SUPABASE_KEY']!);
      addTearDown(client.dispose);
      await client.auth.signInWithPassword(
          email: '$name@example.com', password: env['DEMO_PASSWORD']!);
      return client;
    }

    final lucia = await session('lucia');
    final ana = await session('ana');
    final anaOtherDevice = await session('ana');
    final marcos = await session('marcos');
    final outsider = await session('visitante');
    final luciaId = lucia.auth.currentUser!.id;
    final anaId = ana.auth.currentUser!.id;
    final marcosId = marcos.auth.currentUser!.id;
    final covers = lucia.storage.from(tripCoverBucket);
    final coverPath = '$luciaId/${newOperationId()}.png';
    await covers.uploadBinary(coverPath, base64Decode(demoPng),
        fileOptions: const FileOptions(contentType: 'image/png'));
    final tripFields = {
      'p_title': 'Prueba Lisboa ${DateTime.now().toIso8601String()}',
      'p_destination': 'Lisboa',
      'p_start': '2030-04-03',
      'p_end': '2030-04-05',
      'p_description': '',
      'p_cover': coverPath,
    };
    final trip =
        await lucia.rpc<String>('create_trip_with_cover', params: tripFields);
    expect(await lucia.rpc<String>('create_trip_with_cover', params: tripFields),
        trip);
    await expectLater(
        outsider.rpc<String>('create_trip_with_cover', params: tripFields),
        throwsA(isA<PostgrestException>()));
    await expectLater(
        outsider.storage.from(tripCoverBucket).createSignedUrl(coverPath, 60),
        throwsA(isA<StorageException>()));
    expect(
        await lucia
            .from('trip_members')
            .select('role')
            .eq('trip_id', trip)
            .single(),
        {'role': 'owner'});

    Future<String> invite(String name, String role) =>
        lucia.rpc<String>('create_invitation', params: {
          'p_trip': trip,
          'p_email': '$name@example.com',
          'p_role': role,
        });
    Future<String?> accept(SupabaseClient client, String code) =>
        client.rpc<String?>('accept_invitation', params: {'p_code': code});
    Matcher invitationError(String message) => isA<PostgrestException>()
        .having((error) => error.message, 'message', message);

    final anaCode = await invite('ana', 'editor');
    expect(anaCode, matches(RegExp(r'^[0-9A-F]{5}(-[0-9A-F]{5}){3}$')));
    await expectLater(
        accept(marcos, '00000-00000-00000-00000'),
        throwsA(invitationError('Código de invitación inválido.')));
    await expectLater(accept(marcos, anaCode),
        throwsA(invitationError('La invitación pertenece a otra cuenta.')));
    expect(
        await Future.wait([
          accept(ana, anaCode),
          accept(anaOtherDevice, anaCode.replaceAll('-', '').toLowerCase()),
        ]),
        [trip, trip]);
    expect(
        await lucia
            .from('trip_members')
            .select()
            .eq('trip_id', trip)
            .eq('user_id', anaId),
        hasLength(1));
    final revokedCode = await invite('visitante', 'reader');
    final revokedInvite = await lucia
        .from('trip_invitations')
        .select('id')
        .eq('trip_id', trip)
        .eq('email', 'visitante@example.com')
        .single();
    await lucia.rpc<void>('revoke_invitation',
        params: {'p_trip': trip, 'p_id': revokedInvite['id']});
    await expectLater(accept(outsider, revokedCode),
        throwsA(invitationError('La invitación ha sido revocada.')));
    await accept(marcos, await invite('marcos', 'reader'));
    expect(
        await marcos.from('trips').select('cover_path').eq('id', trip).single(),
        {'cover_path': coverPath});
    expect(
        await marcos.storage.from(tripCoverBucket).createSignedUrl(coverPath, 60),
        isNotEmpty);

    Future<String?> updateCover(SupabaseClient client, String? path) =>
        client.rpc<String?>('update_trip_with_cover', params: {
          ...tripFields,
          'p_id': trip,
          'p_cover': path,
        });
    final newCover = '$luciaId/${newOperationId()}.png';
    await covers.uploadBinary(newCover, base64Decode(demoPng),
        fileOptions: const FileOptions(contentType: 'image/png'));
    await expectLater(updateCover(ana, null), throwsA(isA<PostgrestException>()));
    expect(await updateCover(lucia, newCover), coverPath);
    expect(await updateCover(lucia, newCover), isNull);
    expect(
        await marcos.from('trips').select('cover_path').eq('id', trip).single(),
        {'cover_path': newCover});
    expect(
        await marcos.storage.from(tripCoverBucket).createSignedUrl(newCover, 60),
        isNotEmpty);
    expect(await updateCover(lucia, null), newCover);
    expect(
        await marcos.from('trips').select('cover_path').eq('id', trip).single(),
        {'cover_path': null});
    await covers.remove([coverPath, newCover]);

    final subscribed = Completer<void>();
    final notification = Completer<void>();
    final channel = lucia
        .channel('agenda:$trip',
            opts: const RealtimeChannelConfig(private: true))
        .onBroadcast(
            event: 'activity_changed',
            callback: (_) {
              if (!notification.isCompleted) notification.complete();
            })
        .subscribe((status, error) {
      if (status == RealtimeSubscribeStatus.subscribed &&
          !subscribed.isCompleted) {
        subscribed.complete();
      }
    });
    addTearDown(() => lucia.removeChannel(channel));
    await subscribed.future.timeout(const Duration(seconds: 25));
    final activity = {
      'p_trip': trip,
      'p_id': null,
      'p_title': 'Visita de prueba',
      'p_date': '2030-04-03',
      'p_start': '10:00',
      'p_end': '11:00',
      'p_category': 'visita',
      'p_address': '',
      'p_notes': '',
    };
    final activityId = await ana.rpc<String>('save_activity', params: activity);
    await notification.future.timeout(const Duration(seconds: 25));
    await expectLater(
        marcos
            .from('activities')
            .update({'title': 'Cambio prohibido'}).eq('id', activityId),
        throwsA(isA<PostgrestException>()));
    expect(
        (await lucia
            .from('activities')
            .select('title')
            .eq('id', activityId)
            .single())['title'],
        'Visita de prueba');

    Map<String, dynamic> share(String id, int amount) =>
        {'user_id': id, 'amount_cents': amount};
    Future<String> expense(SupabaseClient client, String title, String payer,
            int amount, List<Map<String, dynamic>> splits,
            {String? id, String? requestId}) =>
        client.rpc<String>(requestId == null ? 'save_expense' : 'create_expense',
            params: {
          'p_trip': trip,
          if (requestId == null) 'p_id': id else 'p_request_id': requestId,
          'p_title': title,
          'p_paid_by': payer,
          'p_amount': amount,
          'p_date': '2030-04-03',
          'p_category': 'otros',
          'p_splits': splits
        });
    final requestId = newOperationId();
    final roundedShares = [
      share(anaId, 334),
      share(marcosId, 333),
      share(luciaId, 333)
    ];
    Future<String> createSample() => expense(lucia, 'Redondeo', luciaId, 1000,
        roundedShares, requestId: requestId);
    await expectLater(
        expense(lucia, 'Incorrecto', luciaId, 2000, [share(luciaId, 1999)],
            requestId: requestId),
        throwsA(isA<PostgrestException>()));
    final retries = await Future.wait([createSample(), createSample()]);
    final sample = retries.first;
    expect(retries.last, sample);
    await expectLater(
        expense(lucia, 'Otro concepto', luciaId, 1000, roundedShares,
            requestId: requestId),
        throwsA(isA<PostgrestException>().having(
            (error) => error.message, 'mensaje', contains('ya se guardó'))));
    final persisted = await lucia
        .from('expense_splits')
        .select('amount_cents')
        .eq('expense_id', sample)
        .order('position');
    expect(persisted.map((row) => row['amount_cents']), [334, 333, 333]);
    await expectLater(
        expense(ana, 'Incorrecto', anaId, 2000, [share(anaId, 1999)]),
        throwsA(isA<PostgrestException>()));
    await expectLater(
        expense(lucia, 'Incorrecto', luciaId, 2000, [share(luciaId, 1999)],
            id: sample),
        throwsA(isA<PostgrestException>()));
    expect(
        (await lucia
            .from('expenses')
            .select('amount_cents')
            .eq('id', sample)
            .single())['amount_cents'],
        1000);
    expect(await lucia.from('expenses').select().eq('trip_id', trip),
        hasLength(1));
    await lucia.rpc<void>('delete_trip_item',
        params: {'p_trip': trip, 'p_kind': 'expense', 'p_id': sample});
    expect(await createSample(), sample);
    expect(await lucia.from('expenses').select().eq('trip_id', trip), isEmpty);
    await expense(ana, 'Alojamiento', anaId, 12000,
        [share(anaId, 4000), share(marcosId, 4000), share(luciaId, 4000)]);
    await expense(lucia, 'Transporte', marcosId, 3000,
        [share(marcosId, 1500), share(luciaId, 1500)]);
    final amounts = await lucia
        .from('expenses')
        .select('paid_by,amount_cents,expense_splits(user_id,amount_cents)')
        .eq('trip_id', trip);
    expect(
        amounts.fold(0, (total, row) => total + (row['amount_cents'] as int)),
        15000);
    for (final expected
        in {anaId: 8000, marcosId: -2500, luciaId: -5500}.entries) {
      var net = 0;
      for (final item in amounts) {
        if (item['paid_by'] == expected.key) net += item['amount_cents'] as int;
        for (final part in item['expense_splits'] as List) {
          if (part['user_id'] == expected.key) {
            net -= part['amount_cents'] as int;
          }
        }
      }
      expect(net, expected.value);
    }

    Future<Map<String, dynamic>> settlement(SupabaseClient client) =>
        client.rpc<Map<String, dynamic>>('trip_settlement',
            params: {'p_trip': trip});
    int marcosPending(Map<String, dynamic> data) =>
        (data['balances'] as List)
            .singleWhere((row) => row['member_id'] == marcosId)['pending_cents']
            as int;
    Future<String> register(int cents, String key) =>
        marcos.rpc<String>('register_trip_payment', params: {
          'p_trip': trip,
          'p_recipient': anaId,
          'p_amount': cents,
          'p_request_id': key.padLeft(32, '0'),
        });
    Future<void> resolve(SupabaseClient client, String id, String action) =>
        client.rpc<void>('resolve_trip_payment', params: {
          'p_trip': trip,
          'p_payment': id,
          'p_action': action,
        });

    expect(await settlement(lucia), isA<Map<String, dynamic>>());
    await expectLater(settlement(outsider), throwsA(isA<PostgrestException>()));
    final initial = await settlement(marcos);
    expect(marcosPending(initial), -2500);
    expect(initial['proposals'], contains({
      'payer_id': marcosId,
      'recipient_id': anaId,
      'amount_cents': 2500,
    }));
    final partial = await register(1000, 'a');
    expect(await register(1000, 'a'), partial);
    expect(marcosPending(await settlement(marcos)), -2500);
    await expectLater(resolve(marcos, partial, 'confirm'),
        throwsA(isA<PostgrestException>()));
    await resolve(ana, partial, 'confirm');
    await resolve(anaOtherDevice, partial, 'confirm');
    expect(marcosPending(await settlement(marcos)), -1500);
    await expectLater(register(1501, 'd'), throwsA(isA<PostgrestException>()));

    final competing = [await register(1000, 'b'), await register(1000, 'c')];
    final outcomes = await Future.wait([
      for (final (index, id) in competing.indexed)
        () async {
          try {
            await resolve(index == 0 ? ana : anaOtherDevice, id, 'confirm');
            return true;
          } on PostgrestException catch (error) {
            expect(error.message, contains('supera la deuda pendiente'));
            return false;
          }
        }(),
    ]);
    expect(outcomes.where((success) => success), hasLength(1));
    final afterRace = await settlement(marcos);
    expect(marcosPending(afterRace), -500);
    expect(
        (afterRace['payments'] as List).map((row) => row['status']),
        unorderedEquals(['confirmed', 'confirmed', 'pending']));
    await resolve(ana, competing[outcomes.indexOf(false)], 'reject');
    final rejected = await settlement(marcos);
    expect(marcosPending(rejected), -500);
    expect(
        (rejected['payments'] as List).map((row) => row['status']),
        unorderedEquals(['confirmed', 'confirmed', 'rejected']));

    final path = '$trip/$luciaId/billete.png';
    await lucia.storage.from(bucket).uploadBinary(path, base64Decode(demoPng),
        fileOptions: const FileOptions(contentType: 'image/png'));
    await lucia.rpc<String>('register_document',
        params: {'p_trip': trip, 'p_title': 'Billete', 'p_path': path});
    expect(await ana.storage.from(bucket).download(path), isNotEmpty);
    await expectLater(outsider.storage.from(bucket).download(path),
        throwsA(isA<StorageException>()));
    final removed = await lucia.rpc<String>('delete_trip_item', params: {
      'p_trip': trip,
      'p_kind': 'document',
      'p_id': (await lucia
          .from('trip_documents')
          .select('id')
          .eq('storage_path', path)
          .single())['id'],
    });
    await lucia.storage.from(bucket).remove([removed]);

    await lucia.rpc<void>('change_member_role',
        params: {'p_trip': trip, 'p_user': anaId, 'p_role': 'reader'});
    await expectLater(ana.rpc<String>('save_activity', params: activity),
        throwsA(isA<PostgrestException>()));
    await lucia.rpc<void>('change_member_role',
        params: {'p_trip': trip, 'p_user': anaId, 'p_role': 'editor'});
    await lucia
        .rpc<void>('archive_trip', params: {'p_trip': trip, 'p_archive': true});
    await expectLater(register(500, 'e'), throwsA(isA<PostgrestException>()));
    await expectLater(ana.rpc<String>('save_activity', params: activity),
        throwsA(isA<PostgrestException>()));
    expect(await ana.from('activities').select().eq('trip_id', trip),
        hasLength(1));
  },
      skip: ready
          ? false
          : 'Configura SUPABASE_URL, SUPABASE_KEY y DEMO_PASSWORD.',
      timeout: const Timeout(Duration(minutes: 3)));
}
