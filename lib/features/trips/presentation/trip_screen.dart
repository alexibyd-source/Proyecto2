import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/backend.dart';
import '../../../core/widgets/common.dart';
import '../../activities/presentation/agenda.dart';
import '../../documents/presentation/documents.dart';
import '../../expenses/presentation/expenses.dart';
import '../../members/presentation/members.dart';
import 'trips_screen.dart';

typedef TripData = ({RowData trip, List<RowData> members, List<RowData> items});

class TripAccess {
  TripAccess(this.backend, this.trip, this.members, this.refresh);
  final Backend backend;
  final RowData trip;
  final List<RowData> members;
  final Future<void> Function() refresh;
  String get id => trip['id'];
  bool get owner => trip['role'] == 'owner';
  bool get archived => trip['archived_at'] != null;
  bool get canCreate => !archived && (owner || trip['role'] == 'editor');
  bool canEdit(RowData row) =>
      canCreate && (owner || row['created_by'] == backend.user);
  Map<String, String> get names => {
    for (final member in members)
      member['user_id'] as String: member['profiles']['display_name'] as String,
  };

  Future<dynamic> rpc(String name, RowData params) =>
      backend.rpc(name, {'p_trip': id, ...params});

  Future<void> remove(
    BuildContext context,
    String kind,
    String label,
    RowData row,
  ) async {
    if (!await confirmDelete(context, label) || !context.mounted) return;
    try {
      final path = await rpc('delete_trip_item', {
        'p_kind': kind,
        'p_id': row['id'],
      }) as String?;
      if (path != null) {
        try {
          await backend.removeFile(path);
        } catch (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text(
                  'Documento retirado. Queda pendiente eliminar el archivo.',
                ),
                action: SnackBarAction(
                  label: 'Reintentar',
                  onPressed: () async {
                    try {
                      await backend.removeFile(path);
                    } catch (error) {
                      if (context.mounted) {
                        showMessage(context, errorText(error));
                      }
                    }
                  },
                ),
              ),
            );
          }
        }
      }
      await refresh();
    } catch (error) {
      if (context.mounted) showMessage(context, errorText(error));
      await refresh();
    }
  }
}

class TripScreen extends StatefulWidget {
  const TripScreen({super.key, required this.backend, required this.id});
  final Backend backend;
  final String id;

  @override
  State<TripScreen> createState() => _TripScreenState();
}

class _TripScreenState extends State<TripScreen> with WidgetsBindingObserver {
  int tab = 0;
  late Future<TripData> data;
  RealtimeChannel? channel;
  Timer? debounce;
  bool reconnecting = false;
  String? connectivity;
  bool managing = false;

  @override
  void initState() {
    super.initState();
    data = load(0);
    WidgetsBinding.instance.addObserver(this);
    if (widget.backend.preview) return;
    channel = widget.backend.client
        .channel(
          'agenda:${widget.id}',
          opts: const RealtimeChannelConfig(private: true),
        )
        .onBroadcast(
          event: 'activity_changed',
          callback: (_) {
            debounce?.cancel();
            debounce = Timer(const Duration(milliseconds: 150), () {
              if (mounted && tab == 0) unawaited(refresh());
            });
          },
        )
        .subscribe((status, error) {
          if (!mounted) return;
          if (status == RealtimeSubscribeStatus.subscribed) {
            if (reconnecting) {
              setState(() {
                reconnecting = false;
                connectivity = 'Conexión recuperada. Actualizando agenda…';
              });
            }
            if (tab == 0) unawaited(refresh());
          } else if (status == RealtimeSubscribeStatus.channelError ||
              status == RealtimeSubscribeStatus.timedOut ||
              status == RealtimeSubscribeStatus.closed) {
            setState(() {
              reconnecting = true;
              connectivity = 'Agenda en directo desconectada. Puedes recargar manualmente.';
            });
          }
        }, const Duration(seconds: 15));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refresh());
  }

  @override
  void dispose() {
    debounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    final activeChannel = channel;
    if (activeChannel != null) {
      unawaited(widget.backend.client.removeChannel(activeChannel));
    }
    super.dispose();
  }

  Future<TripData> load(int selected) async {
    final backend = widget.backend;
    final id = widget.id;
    final trip = await backend.trip(id);
    final items = switch (selected) {
      0 => backend.activities(id),
      1 => backend.expenses(id),
      2 => backend.documents(id),
      _ =>
        trip['role'] == 'owner'
            ? backend.invites(id)
            : Future.value(<RowData>[]),
    };
    final rows = await items;
    return (trip: trip, members: await backend.members(id), items: rows);
  }

  Future<void> refresh() async {
    if (!mounted) return;
    final request = load(tab);
    setState(() {
      data = request;
    });
    try {
      await request;
    } catch (_) {
      /* AsyncPanel renders the error. */
    }
  }

  Future<void> manage(String action, TripAccess access) async {
    if (managing) return;
    setState(() => managing = true);
    try {
      if (action == 'edit') {
        if (!await editTrip(context, widget.backend, access.trip)) return;
      } else {
        await access.rpc('archive_trip', {'p_archive': !access.archived});
      }
      await refresh();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => managing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: Masthead(
      back: true,
      actions: [
        JournalIcon(
          icon: const Icon(Icons.refresh),
          tooltip: 'Recargar viaje',
          onPressed: refresh,
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: AsyncPanel(
            future: data,
            key: ValueKey(tab),
            retry: refresh,
            content: (result) {
              final access = TripAccess(
                widget.backend,
                result.trip,
                result.members,
                refresh,
              );
              final trip = result.trip;
              final wide = MediaQuery.sizeOf(context).width >= 740;
              final cover =
                  wide &&
                  (trip['destination'] as String).toLowerCase().contains(
                    'lisboa',
                  );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    margin: EdgeInsets.fromLTRB(
                      wide ? 18 : 10,
                      wide ? 22 : 10,
                      wide ? 18 : 10,
                      7,
                    ),
                    decoration: BoxDecoration(
                      color: ink,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: wide ? 26 : 16,
                                vertical: wide ? 21 : 12,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '${trip['destination']} · ${roleLabel(trip['role'])}${access.archived ? ' · Archivado' : ''}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: butter,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    trip['title'],
                                    style: display(
                                      wide ? 38 : 28,
                                      color: sheet,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 7),
                                  Text(
                                    '${dateLabel(trip['start_date'])} – ${dateLabel(trip['end_date'])}',
                                    style: const TextStyle(
                                      color: paper,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if ((trip['description'] as String?)
                                          ?.trim()
                                          .isNotEmpty ==
                                      true)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        trip['description'],
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xffd0dcd4),
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          if (access.owner)
                            Align(
                              alignment: Alignment.topRight,
                              child: PopupMenuButton<String>(
                                tooltip: 'Gestionar viaje',
                                icon: const Icon(
                                  Icons.more_horiz,
                                  color: sheet,
                                ),
                                enabled: !managing,
                                onSelected: (value) => manage(value, access),
                                itemBuilder: (_) => [
                                  if (!access.archived)
                                    const PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Editar viaje'),
                                    ),
                                  PopupMenuItem(
                                    value: 'archive',
                                    child: Text(
                                      access.archived
                                          ? 'Reactivar viaje'
                                          : 'Archivar viaje',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (cover)
                            SizedBox(
                              width: 245,
                              child: Image.asset(
                                poster,
                                fit: BoxFit.cover,
                                excludeFromSemantics: true,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: SignatureTabs(
                      labels: const [
                        'Agenda',
                        'Gastos',
                        'Documentos',
                        'Miembros',
                      ],
                      icons: const [
                        Icons.event_outlined,
                        Icons.account_balance_wallet_outlined,
                        Icons.folder_outlined,
                        Icons.group_outlined,
                      ],
                      selected: tab,
                      onSelect: (next) {
                        if (next != tab) {
                          setState(() => tab = next);
                          unawaited(refresh());
                        }
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  if (tab == 0 && connectivity != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      child: Text(connectivity!),
                    ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: wide ? 12 : 0),
                      child: switch (tab) {
                        0 => Agenda(access: access, rows: result.items),
                        1 => Expenses(access: access, rows: result.items),
                        2 => Documents(access: access, rows: result.items),
                        _ => Members(access: access, invitations: result.items),
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
