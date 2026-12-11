import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../../core/services/backend.dart';
import '../../../core/widgets/common.dart';
import '../../admin/presentation/admin_screen.dart';
import '../../auth/presentation/profile_screen.dart';
import 'trip_cover.dart';
import 'trip_screen.dart';

enum _TripOrder { date, title }

String _searchText(String text) {
  const vowels = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u'};
  return text.toLowerCase().replaceAllMapped(
    RegExp('[áéíóúü]'),
    (match) => vowels[match[0]]!,
  );
}

Future<bool> editTrip(
  BuildContext context,
  Backend backend, [
  RowData? existing,
]) async {
  var title = existing?['title'] as String? ?? '';
  var destination = existing?['destination'] as String? ?? '';
  var description = existing?['description'] as String? ?? '';
  var start = existing == null
      ? DateUtils.dateOnly(DateTime.now())
      : DateTime.parse(existing['start_date']);
  var end = existing == null ? start : DateTime.parse(existing['end_date']);
  final originalCoverPath = existing?['cover_path'] as String?;
  CoverSelection? cover;
  var coverChanged = false;
  String? coverPath;
  String? uploadedPath;
  final pendingCovers = <String>{};
  final saved = await openForm(
    context,
    existing == null ? 'Crear viaje' : 'Editar viaje',
    [
      textField('Título', title, (v) => title = v, validator: requiredText),
      textField(
        'Destino',
        destination,
        (v) => destination = v,
        validator: requiredText,
      ),
      DateField(label: 'Inicio', initial: start, save: (v) => start = v),
      DateField(
        label: 'Fin',
        initial: end,
        save: (v) => end = v,
        validate: (v) => v!.isBefore(start)
            ? 'El fin debe ser igual o posterior al inicio'
            : null,
      ),
      textField('Descripción', description, (v) => description = v, lines: 3),
      TripCoverField(
        currentCover: originalCoverPath == null
            ? null
            : TripCoverImage(backend: backend, path: originalCoverPath),
        onChanged: (value) {
          cover = value;
          coverChanged = true;
          coverPath = null;
        },
      ),
    ],
    () async {
      final fields = {
        'p_title': title,
        'p_destination': destination,
        'p_start': dateKey(start),
        'p_end': dateKey(end),
        'p_description': description.trim(),
      };
      final selected = cover;
      if (selected == null && (existing == null || !coverChanged)) {
        await backend.rpc('save_trip', {'p_id': existing?['id'], ...fields});
        return;
      }

      String? path;
      if (selected != null) {
        path = coverPath ??= backend.tripCoverPath(selected.extension);
        pendingCovers.add(path);
        if (uploadedPath != path) {
          await backend.uploadTripCover(path, selected.bytes, selected.mime);
          uploadedPath = path;
        }
      }
      if (existing == null) {
        await backend.rpc('create_trip_with_cover', {
          ...fields,
          'p_cover': path,
        });
      } else {
        final previousPath = await backend.rpc('update_trip_with_cover', {
          'p_id': existing['id'],
          ...fields,
          'p_cover': path,
        }) as String?;
        if (previousPath != null) pendingCovers.add(previousPath);
        if (originalCoverPath != null && originalCoverPath != path) {
          pendingCovers.add(originalCoverPath);
        }
      }
      pendingCovers.remove(path);
    },
  );
  if (pendingCovers.isNotEmpty) {
    try {
      await backend.cleanTripCovers(pendingCovers.toList());
    } catch (_) {
      // A cleanup failure does not invalidate a successfully saved trip.
    }
  }
  return saved;
}

class TripsScreen extends StatefulWidget {
  const TripsScreen({super.key, required this.backend, this.openPreviewAuth});
  final Backend backend;
  final void Function(BuildContext)? openPreviewAuth;

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  late final _adminAccess = _hasAdminAccess();

  Future<bool> _hasAdminAccess() async {
    if (widget.backend.preview) return false;
    try {
      return await widget.backend.rpc('is_superadmin', {}) == true;
    } catch (_) {
      return false;
    }
  }

  late Future<List<RowData>> data = widget.backend.trips().timeout(
    panelTimeout,
  );
  bool archived = false;
  bool signingOut = false;
  final search = TextEditingController();
  _TripOrder order = _TripOrder.date;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    final request = widget.backend.trips().timeout(panelTimeout);
    setState(() {
      data = request;
    });
    try {
      await request;
    } catch (_) {
      /* AsyncPanel renders the error. */
    }
  }

  Future<void> profile() => Navigator.push<void>(
    context,
    MaterialPageRoute(builder: (_) => ProfileScreen(backend: widget.backend)),
  );

  Future<void> accept() async {
    var code = '';
    String? id;
    final accepted = await openForm(
      context,
      'Aceptar invitación',
      [
        textField(
          'Código de invitación',
          null,
          (v) => code = v,
          validator: requiredText,
        ),
      ],
      () async {
        id = await widget.backend.rpc('accept_invitation', {
          'p_code': code.trim(),
        }) as String?;
        if (id == null) {
          throw const PostgrestException(
            message: 'Comprueba el código de seis dígitos y el correo de tu cuenta. Si has hecho varios intentos, espera 15 minutos.',
          );
        }
      },
    );
    if (!mounted || !accepted) return;
    showMessage(context, 'Ya formas parte del viaje.');
    await openTrip(id!);
  }

  Future<void> openTrip(String id) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => TripScreen(backend: widget.backend, id: id),
      ),
    );
    if (mounted) await refresh();
  }

  Future<void> signOut() async {
    if (signingOut) return;
    setState(() => signingOut = true);
    try {
      await widget.backend.client.auth.signOut();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => signingOut = false);
    }
  }

  Future<void> create() async {
    if (await editTrip(context, widget.backend) && mounted) await refresh();
  }

  List<RowData> _filterTrips(List<RowData> rows, String query) =>
      rows
          .where(
            (trip) =>
                _searchText('${trip['title']} ${trip['destination']}')
                    .contains(query),
          )
          .toList()
        ..sort((first, second) {
          if (order == _TripOrder.title) {
            return _searchText(first['title'])
                .compareTo(_searchText(second['title']));
          }
          final byDate = (first['start_date'] as String).compareTo(
            second['start_date'],
          );
          return archived ? -byDate : byDate;
        });

  Widget _buildFilters(int active, int past) => LayoutBuilder(
    builder: (context, constraints) {
      final tabs = SignatureTabs(
        labels: ['Activos ($active)', 'Archivados ($past)'],
        selected: archived ? 1 : 0,
        onSelect: (value) => setState(() => archived = value == 1),
      );
      final searchBox = TextField(
        controller: search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: 'Buscar viajes',
          hintText: 'Nombre o destino',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Limpiar búsqueda',
                  onPressed: () => setState(search.clear),
                  icon: const Icon(Icons.close_rounded),
                ),
        ),
      );
      final sort = TravelPopupMenuButton<_TripOrder>(
        tooltip: 'Ordenar viajes',
        icon: const Icon(Icons.sort_rounded),
        style: IconButton.styleFrom(
          backgroundColor: context.travelColors.primaryContainer,
          foregroundColor: context.travelColors.onPrimaryContainer,
        ),
        onSelected: (value) => setState(() => order = value),
        itemBuilder: (_) => [
          CheckedPopupMenuItem(
            value: _TripOrder.date,
            checked: order == _TripOrder.date,
            child: const Text('Por fecha'),
          ),
          CheckedPopupMenuItem(
            value: _TripOrder.title,
            checked: order == _TripOrder.title,
            child: const Text('Por nombre'),
          ),
        ],
      );
      final searchTools = Row(
        children: [
          Expanded(child: searchBox),
          const SizedBox(width: 8),
          sort,
        ],
      );
      if (constraints.maxWidth >= 660) {
        return Row(
          children: [
            Expanded(
              child: Align(alignment: Alignment.centerLeft, child: tabs),
            ),
            const SizedBox(width: 14),
            SizedBox(width: 350, child: searchTools),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [tabs, const SizedBox(height: 10), searchTools],
      );
    },
  );

  Widget _buildCover(bool wide, List<RowData> active) {
    final overview = Padding(
      padding: EdgeInsets.fromLTRB(wide ? 26 : 16, 16, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.explore_outlined, color: butter, size: 31),
          const SizedBox(height: 12),
          Text('Mis viajes', style: display(wide ? 67 : 42, color: onDark)),
          const SizedBox(height: 9),
          const Text(
            'Tu itinerario, tus gastos y tus compañeros de viaje.',
            style: TextStyle(
              color: Color(0xffe4ebe7),
              height: 1.4,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 19),
          Wrap(
            spacing: 9,
            runSpacing: 8,
            children: [
              if (widget.backend.preview && active.isNotEmpty)
                JournalButton.icon(
                  onPressed: () => openTrip(active.first['id']),
                  label: const Text('Explorar viaje'),
                  icon: const Icon(Icons.arrow_forward),
                  highlighted: true,
                ),
              if (!widget.backend.preview) ...[
                JournalButton.icon(
                  onPressed: create,
                  label: const Text('Crear viaje'),
                  icon: const Icon(Icons.add),
                  highlighted: true,
                ),
                JournalButton.outline(
                  onPressed: accept,
                  label: const Text('Aceptar invitación'),
                  icon: const Icon(Icons.mail_outline),
                ),
              ],
            ],
          ),
        ],
      ),
    );
    return TravelReveal(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: TravelBackdrop(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: wide
                ? Row(
                    children: [
                      Expanded(flex: 9, child: overview),
                      const SizedBox(width: 8),
                      const Expanded(flex: 11, child: Postcard(height: 270)),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [const Postcard(height: 118), overview],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildResults(List<RowData> trips, String query) => TravelReveal(
    key: ValueKey((archived, trips.map((trip) => trip['id']).join(','))),
    milliseconds: 220,
    child: LayoutBuilder(
      builder: (context, grid) {
        if (trips.isEmpty) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(7),
              child: JournalRow(
                leading: Icon(
                  query.isNotEmpty
                      ? Icons.search_off_rounded
                      : archived
                      ? Icons.inventory_2_outlined
                      : Icons.luggage_outlined,
                ),
                title: Text(
                  query.isNotEmpty
                      ? 'No hay viajes que coincidan'
                      : archived
                      ? 'Todavía no tienes viajes archivados.'
                      : 'Crea tu primer viaje o acepta una invitación para empezar.',
                ),
                subtitle: query.isNotEmpty
                    ? const Text('Prueba con otro nombre o destino.')
                    : null,
              ),
            ),
          );
        }
        const gap = 16.0;
        final columns = grid.maxWidth >= 900 && trips.length > 1 ? 2 : 1;
        final width = (grid.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final trip in trips)
              SizedBox(
                key: ValueKey(trip['id']),
                width: width,
                child: _TripTicket(
                  backend: widget.backend,
                  trip: trip,
                  open: () => openTrip(trip['id']),
                ),
              ),
          ],
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: Masthead(
      actions: [
        if (widget.backend.preview)
          const Text('Vista previa', style: smallLabel),
        FutureBuilder<bool>(
          future: _adminAccess,
          builder: (context, admin) => TravelPopupMenuButton<String>(
            enabled: !signingOut,
            tooltip: 'Mi cuenta',
            icon: const Icon(Icons.account_circle_outlined),
            onSelected: (value) {
              if (value == 'perfil') {
                profile();
              } else if (value == 'admin') {
                Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => AdminScreen(backend: widget.backend),
                  ),
                );
              } else if (widget.backend.preview) {
                widget.openPreviewAuth?.call(context);
              } else {
                signOut();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'perfil', child: Text('Mi perfil')),
              if (admin.data == true)
                const PopupMenuItem(
                  value: 'admin',
                  child: Text('Administración'),
                ),
              if (widget.openPreviewAuth != null)
                const PopupMenuItem(
                  value: 'acceso',
                  child: Text('Demo de acceso'),
                )
              else if (!widget.backend.preview)
                const PopupMenuItem(
                  value: 'salir',
                  child: Text('Cerrar sesión'),
                ),
            ],
          ),
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: AsyncPanel(
        future: data,
        retry: refresh,
        loadingLabel: 'Cargando tus viajes…',
        errorLabel: 'No se pudieron cargar tus viajes',
        content: (rows) {
          final active = rows
              .where((row) => row['archived_at'] == null)
              .toList();
          final past = rows.where((row) => row['archived_at'] != null).toList();
          final query = _searchText(search.text.trim());
          final trips = _filterTrips(archived ? past : active, query);
          return RefreshIndicator(
            onRefresh: refresh,
            child: LayoutBuilder(
              builder: (context, bounds) {
                final wide = bounds.maxWidth >= 740;
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    wide ? 32 : 14,
                    wide ? 30 : 14,
                    wide ? 32 : 14,
                    32,
                  ),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildCover(wide, active),
                            SizedBox(height: wide ? 28 : 18),
                            _buildFilters(active.length, past.length),
                            const SizedBox(height: 13),
                            if (query.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 9),
                                child: Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    trips.length == 1
                                        ? '1 resultado'
                                        : '${trips.length} resultados',
                                    style: TextStyle(
                                      color:
                                          context.travelColors.onSurfaceVariant,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),
                            _buildResults(trips, query),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    ),
  );
}

class _TripTicket extends StatefulWidget {
  const _TripTicket({
    required this.backend,
    required this.trip,
    required this.open,
  });

  final Backend backend;
  final RowData trip;
  final VoidCallback open;

  @override
  State<_TripTicket> createState() => _TripTicketState();
}

class _TripTicketState extends State<_TripTicket> {
  bool hovered = false;
  bool focused = false;

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    final start = DateTime.parse(trip['start_date']);
    final archived = trip['archived_at'] != null;
    final destination = trip['destination'] as String;
    final colors = context.travelColors;
    final accent = archived ? colors.error : colors.primary;
    final onAccent = archived ? colors.onError : colors.onPrimary;
    final tint = archived ? colors.errorContainer : colors.primaryContainer;
    final highlighted = hovered || focused;
    final duration = travelMotion(context, 210);
    final path = trip['cover_path'] as String?;
    final fallback = destination.toLowerCase().contains('lisboa')
        ? Image.asset(poster, fit: BoxFit.cover, excludeFromSemantics: true)
        : const TravelBackdrop(
            child: Center(
              child: Icon(
                Icons.flight_takeoff_rounded,
                color: butter,
                size: 37,
              ),
            ),
          );
    final artwork = ClipRect(
      child: AnimatedScale(
        scale: highlighted && duration != Duration.zero ? 1.07 : 1,
        duration: duration,
        curve: Curves.easeOutCubic,
        child: path == null
            ? fallback
            : TripCoverImage(
                backend: widget.backend,
                path: path,
                fallback: fallback,
              ),
      ),
    );
    final info = Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: 55, minHeight: 65),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  DateFormat('dd').format(start),
                  style: display(27, color: accent),
                ),
                Text(
                  DateFormat(
                    'MMM',
                    'es',
                  ).format(start).replaceAll('.', '').toUpperCase(),
                  style: smallLabel.copyWith(color: accent),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trip['title'],
                  style: display(24),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 5),
                Text(
                  '$destination · ${roleLabel(trip['role'])}',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${dateLabel(trip['start_date'])} – ${dateLabel(trip['end_date'])}',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          AnimatedContainer(
            duration: duration,
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: highlighted ? accent : tint,
            ),
            child: AnimatedSlide(
              duration: duration,
              offset: highlighted && duration != Duration.zero
                  ? const Offset(.07, 0)
                  : Offset.zero,
              child: Icon(
                Icons.arrow_forward_rounded,
                size: 19,
                color: highlighted ? onAccent : accent,
              ),
            ),
          ),
        ],
      ),
    );
    return MouseRegion(
      onEnter: (_) => setState(() => hovered = true),
      onExit: (_) => setState(() => hovered = false),
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(
          0,
          highlighted && duration != Duration.zero ? -3 : 0,
          0,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(21),
          boxShadow: [
            BoxShadow(
              color: highlighted
                  ? const Color(0x33142e37)
                  : const Color(0x13142e37),
              blurRadius: highlighted ? 28 : 15,
              offset: Offset(0, highlighted ? 12 : 5),
            ),
          ],
        ),
        child: Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            side: BorderSide(
              color: highlighted ? accent : colors.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(21),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.open,
            onFocusChange: (value) => setState(() => focused = value),
            hoverColor: Colors.transparent,
            focusColor: Colors.transparent,
            child: LayoutBuilder(
              builder: (context, card) {
                if (card.maxWidth < 610) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: 92, child: artwork),
                      info,
                    ],
                  );
                }
                final imageWidth = card.maxWidth * .30;
                return Stack(
                  children: [
                    Positioned.fill(
                      right: card.maxWidth - imageWidth,
                      child: artwork,
                    ),
                    Padding(
                      padding: EdgeInsets.only(left: imageWidth),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 132),
                        child: info,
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
}
