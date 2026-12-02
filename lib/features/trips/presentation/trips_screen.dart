import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../../core/services/backend.dart';
import '../../../core/widgets/common.dart';
import '../../auth/presentation/profile_screen.dart';
import 'trip_screen.dart';

Future<bool> editTrip(
  BuildContext context,
  Backend backend, [
  RowData? existing,
]) {
  var title = existing?['title'] as String? ?? '';
  var destination = existing?['destination'] as String? ?? '';
  var description = existing?['description'] as String? ?? '';
  var start = existing == null
      ? DateUtils.dateOnly(DateTime.now())
      : DateTime.parse(existing['start_date']);
  var end = existing == null ? start : DateTime.parse(existing['end_date']);
  return openForm(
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
    ],
    () async {
      await backend.rpc('save_trip', {
        'p_id': existing?['id'],
        'p_title': title,
        'p_destination': destination,
        'p_start': dateKey(start),
        'p_end': dateKey(end),
        'p_description': description.trim(),
      });
    },
  );
}

class TripsScreen extends StatefulWidget {
  const TripsScreen({super.key, required this.backend});
  final Backend backend;

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  late Future<List<RowData>> data = widget.backend.trips();
  bool archived = false;
  bool signingOut = false;

  Future<void> refresh() async {
    final request = widget.backend.trips();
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
            message:
                'Comprueba el código y el correo de tu cuenta. Si has hecho varios intentos, espera 15 minutos.',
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

  Widget _buildCover(bool wide, List<RowData> active) => TravelReveal(
    child: TravelCover(
      portrait: !wide,
      child: Stack(
        children: [
          Positioned(
            right: 15,
            top: 15,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xe6142e37),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.place_outlined, size: 15, color: butter),
                    SizedBox(width: 5),
                    Text(
                      'Lisboa, Portugal',
                      style: TextStyle(
                        color: sheet,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              wide ? 38 : 20,
              wide ? 64 : 117,
              wide ? 38 : 20,
              wide ? 55 : 23,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mis viajes',
                      style: display(wide ? 76 : 48, color: sheet),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Tu itinerario, tus gastos y tus compañeros de viaje.',
                      style: TextStyle(
                        color: Color(0xffe4ebe7),
                        height: 1.45,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Wrap(
                      spacing: 10,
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
              ),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: Masthead(
      actions: [
        if (widget.backend.preview)
          const Text('Vista previa', style: smallLabel)
        else
          PopupMenuButton<String>(
            enabled: !signingOut,
            tooltip: 'Mi cuenta',
            icon: const Icon(Icons.account_circle_outlined),
            onSelected: (value) {
              if (value == 'perfil') {
                profile();
              } else {
                signOut();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'perfil', child: Text('Mi perfil')),
              PopupMenuItem(value: 'salir', child: Text('Cerrar sesión')),
            ],
          ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: AsyncPanel(
        future: data,
        retry: refresh,
        content: (rows) {
          final active = rows
              .where((row) => row['archived_at'] == null)
              .toList();
          final past = rows.where((row) => row['archived_at'] != null).toList();
          final trips = archived ? past : active;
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
                            Align(
                              alignment: Alignment.centerLeft,
                              child: SignatureTabs(
                                labels: [
                                  'Activos (${active.length})',
                                  'Archivados (${past.length})',
                                ],
                                selected: archived ? 1 : 0,
                                onSelect: (value) =>
                                    setState(() => archived = value == 1),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TravelReveal(
                              key: ValueKey(archived),
                              child: LayoutBuilder(
                                builder: (context, grid) {
                                  const gap = 14.0;
                                  final columns =
                                      grid.maxWidth >= 810 && trips.length > 1
                                      ? 2
                                      : 1;
                                  final width =
                                      (grid.maxWidth - gap * (columns - 1)) /
                                      columns;
                                  if (trips.isEmpty) {
                                    return Card(
                                      child: JournalRow(
                                        leading: Icon(
                                          archived
                                              ? Icons.inventory_2_outlined
                                              : Icons.luggage_outlined,
                                        ),
                                        title: Text(
                                          archived
                                              ? 'Todavía no tienes viajes archivados.'
                                              : 'Crea tu primer viaje o acepta una invitación para empezar.',
                                        ),
                                      ),
                                    );
                                  }
                                  return Wrap(
                                    spacing: gap,
                                    runSpacing: gap,
                                    children: [
                                      for (final trip in trips)
                                        SizedBox(
                                          key: ValueKey(trip['id']),
                                          width: width,
                                          child: _TripTicket(
                                            trip: trip,
                                            open: () => openTrip(trip['id']),
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              ),
                            ),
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
  const _TripTicket({required this.trip, required this.open});

  final RowData trip;
  final VoidCallback open;

  @override
  State<_TripTicket> createState() => _TripTicketState();
}

class _TripTicketState extends State<_TripTicket> {
  bool hovered = false;

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    final start = DateTime.parse(trip['start_date']);
    final archived = trip['archived_at'] != null;
    final accent = archived ? ember : pine;
    final tint = archived ? const Color(0xfff7e9df) : mint;
    final duration = travelMotion(context, 180);
    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      transform: Matrix4.translationValues(
        0,
        hovered && duration != Duration.zero ? -3 : 0,
        0,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: hovered ? const Color(0x22142e37) : const Color(0x09142e37),
            blurRadius: hovered ? 19 : 9,
            offset: Offset(0, hovered ? 8 : 3),
          ),
        ],
      ),
      child: Material(
        color: sheet,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: hovered ? accent : rule),
          borderRadius: BorderRadius.circular(20),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.open,
          onHover: (value) => setState(() => hovered = value),
          hoverColor: Colors.transparent,
          focusColor: tint,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  constraints: const BoxConstraints(
                    minWidth: 58,
                    minHeight: 70,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: tint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        DateFormat('dd').format(start),
                        style: display(29, color: accent),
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
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(trip['title'], style: display(24)),
                      const SizedBox(height: 5),
                      Text(
                        '${trip['destination']} · ${roleLabel(trip['role'])}',
                        style: const TextStyle(
                          color: muted,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${dateLabel(trip['start_date'])} – ${dateLabel(trip['end_date'])}',
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                AnimatedContainer(
                  duration: duration,
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: hovered ? accent : tint,
                  ),
                  child: Icon(
                    Icons.arrow_forward,
                    size: 18,
                    color: hovered ? sheet : accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
