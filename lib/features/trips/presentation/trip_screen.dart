import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/backend.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../core/widgets/travel_appearance.dart' show useIOSGlass;
import '../../activities/presentation/agenda.dart';
import '../../documents/presentation/documents.dart';
import '../../expenses/presentation/expenses.dart';
import '../../members/presentation/members.dart';
import 'trip_navigation.dart';
import 'trips_screen.dart';

typedef TripOverview = ({RowData trip, List<RowData> members});

class TripAccess {
  TripAccess(this.backend, this.trip, this.members, this.refresh);
  final Backend backend;
  final RowData trip;
  final List<RowData> members;
  final Future<void> Function() refresh;
  String get id => trip['id'];
  bool get owner => trip['role'] == 'owner';
  bool get canManage => owner && !backend.preview;
  bool get archived => trip['archived_at'] != null;
  bool get canCreate =>
      !backend.preview && !archived && (owner || trip['role'] == 'editor');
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
  TripSection tab = TripSection.agenda;
  late Future<TripOverview> overview;
  late Future<List<RowData>> sectionData;
  RealtimeChannel? channel;
  Timer? debounce;
  bool reconnecting = false;
  String? connectivity;
  bool managing = false;
  final _glassSource = GlobalKey();
  final _glassScene = ValueNotifier<GlassSample?>(null);
  Timer? _glassTimer;
  bool _capturingGlass = false;

  void _scheduleGlassCapture() {
    if (_glassTimer?.isActive ?? false) return;
    _glassTimer = Timer(const Duration(milliseconds: 110), () {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted || _glassSource.currentContext == null) return;
        if (_capturingGlass) {
          _scheduleGlassCapture();
          return;
        }
        _capturingGlass = true;
        final next = await captureGlass(_glassSource);
        _capturingGlass = false;
        if (next == null) return;
        if (!mounted || _glassSource.currentContext == null) {
          next.image.dispose();
          return;
        }
        final previous = _glassScene.value;
        _glassScene.value = next;
        previous?.image.dispose();
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    });
  }

  @override
  void initState() {
    super.initState();
    overview = _loadOverview().timeout(panelTimeout);
    sectionData = _loadSection(tab, overview);
    // The section panel mounts once the overview is available.
    sectionData.ignore();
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
              if (mounted && tab == TripSection.agenda) unawaited(refresh());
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
            if (tab == TripSection.agenda) unawaited(refresh());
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
    _glassTimer?.cancel();
    _glassScene.value?.image.dispose();
    _glassScene.dispose();
    debounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    final activeChannel = channel;
    if (activeChannel != null) {
      unawaited(widget.backend.client.removeChannel(activeChannel));
    }
    super.dispose();
  }

  Future<TripOverview> _loadOverview() async {
    final backend = widget.backend;
    final id = widget.id;
    final trip = await backend.trip(id);
    final members = await backend.members(id);
    return (trip: trip, members: members);
  }

  Future<List<RowData>> _loadSection(
    TripSection selected,
    Future<TripOverview> tripOverview,
  ) async {
    final trip = (await tripOverview).trip;
    final backend = widget.backend;
    final id = widget.id;
    final request = switch (selected) {
      TripSection.agenda => backend.activities(id),
      TripSection.expenses => backend.expenses(id),
      TripSection.documents => backend.documents(id),
      TripSection.members =>
        trip['role'] == 'owner'
            ? backend.invites(id)
            : Future.value(<RowData>[]),
    };
    return request.timeout(panelTimeout);
  }

  Future<void> refresh({TripSection? section}) async {
    if (!mounted) return;
    final selected = section ?? tab;
    final tripOverview = section == null
        ? _loadOverview().timeout(panelTimeout)
        : overview;
    final request = _loadSection(selected, tripOverview);
    setState(() {
      tab = selected;
      overview = tripOverview;
      sectionData = request;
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

  Widget _buildHeader(TripAccess access, {required bool wide}) {
    final trip = access.trip;
    final destination = trip['destination'] as String;
    final hasCover = wide && destination.toLowerCase().contains('lisboa');
    final description = (trip['description'] as String?)?.trim();
    return TravelCover(
      showImage: hasCover,
      portrait: !wide,
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              wide ? 26 : 15,
              wide ? 22 : 13,
              access.canManage ? 56 : 15,
              wide ? 21 : 13,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: hasCover ? 430 : double.infinity,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.place_outlined, size: 15, color: butter),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '$destination · ${roleLabel(trip['role'])}${access.archived ? ' · Archivado' : ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: butter,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    trip['title'],
                    style: display(wide ? 46 : 31, color: onDark),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 13,
                        color: onDark,
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          '${dateLabel(trip['start_date'])} – ${dateLabel(trip['end_date'])}',
                          style: const TextStyle(color: onDark, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                  if (description != null && description.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xffdae7e0),
                          fontSize: 13,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (access.canManage)
            Positioned(
              top: 5,
              right: 6,
              child: Material(
                color: const Color(0xf022484b),
                shape: const CircleBorder(),
                child: GlassMenuButton<String>(
                  tooltip: 'Gestionar viaje',
                  icon: const Icon(Icons.tune_rounded, color: butter),
                  enabled: !managing,
                  position: PopupMenuPosition.under,
                  onSelected: (value) => manage(value, access),
                  itemBuilder: (_) => [
                    if (!access.archived)
                      PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(
                              Icons.edit_outlined,
                              size: 19,
                              color: context.travelColors.primary,
                            ),
                            const SizedBox(width: 10),
                            const Text('Editar viaje'),
                          ],
                        ),
                      ),
                    PopupMenuItem(
                      value: 'archive',
                      child: Row(
                        children: [
                          Icon(
                            access.archived
                                ? Icons.unarchive_outlined
                                : Icons.archive_outlined,
                            size: 19,
                            color: access.archived
                                ? context.travelColors.primary
                                : context.travelColors.error,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            access.archived
                                ? 'Reactivar viaje'
                                : 'Archivar viaje',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSection(TripAccess access, {required bool wide}) {
    final colors = context.travelColors;
    final section = tab;
    return Material(
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(22),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(13, wide ? 13 : 8, 13, wide ? 13 : 8),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(bottom: BorderSide(color: colors.outlineVariant)),
            ),
            child: Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: Icon(
                      tab.icon,
                      color: colors.onPrimaryContainer,
                      size: 19,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      tab.title,
                      style: display(wide ? 26 : 20),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (tab == TripSection.agenda && connectivity != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Text(connectivity!),
            ),
          Expanded(
            child: AsyncPanel(
              key: ValueKey(section),
              future: sectionData,
              loadingLabel: 'Cargando ${section.label.toLowerCase()}…',
              errorLabel: 'No se pudo cargar esta sección',
              retry: () => unawaited(refresh(section: section)),
              content: (rows) {
                if (useIOSGlass(context)) _scheduleGlassCapture();
                return TravelReveal(
                  milliseconds: 240,
                  child: switch (section) {
                    TripSection.agenda => Agenda(access: access, rows: rows),
                    TripSection.expenses => Expenses(
                      access: access,
                      rows: rows,
                    ),
                    TripSection.documents => Documents(
                      access: access,
                      rows: rows,
                    ),
                    TripSection.members => Members(
                      access: access,
                      invitations: rows,
                    ),
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: Masthead(
      back: true,
      actions: [
        JournalIcon(
          icon: const Icon(Icons.refresh_rounded),
          tooltip: 'Recargar viaje',
          onPressed: refresh,
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: AsyncPanel(
            future: overview,
            retry: refresh,
            loadingLabel: 'Cargando el viaje…',
            errorLabel: 'No se pudo abrir el viaje',
            content: (result) {
              final access = TripAccess(
                widget.backend,
                result.trip,
                result.members,
                refresh,
              );
              return LayoutBuilder(
                builder: (context, bounds) {
                  final wide = bounds.maxWidth >= 820;
                  final glass = useIOSGlass(context);
                  final menu = TripNavigation(
                    side: wide,
                    glassScene: glass ? _glassScene : null,
                    selected: tab,
                    onSelect: (next) {
                      if (next != tab) unawaited(refresh(section: next));
                    },
                  );
                  final body = _buildSection(access, wide: wide);
                  if (glass) _scheduleGlassCapture();
                  final section = glass
                      ? NotificationListener<ScrollNotification>(
                          onNotification: (_) {
                            _scheduleGlassCapture();
                            return false;
                          },
                          child: RepaintBoundary(
                            key: _glassSource,
                            child: body,
                          ),
                        )
                      : body;
                  return Padding(
                    padding: EdgeInsets.fromLTRB(
                      wide ? 18 : 10,
                      10,
                      wide ? 18 : 10,
                      9,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (bounds.maxHeight >= 350) ...[
                          _buildHeader(access, wide: wide),
                          SizedBox(height: wide ? 15 : 9),
                        ],
                        Expanded(
                          child: wide
                              ? Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: 215,
                                      child: SingleChildScrollView(child: menu),
                                    ),
                                    const SizedBox(width: 15),
                                    Expanded(child: section),
                                  ],
                                )
                              : section,
                        ),
                        if (!wide) ...[const SizedBox(height: 8), menu],
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    ),
  );
}
