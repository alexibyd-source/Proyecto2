import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/backend.dart';
import '../../../core/widgets/common.dart';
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
    setState(() => data = request);
    try {
      await request;
    } catch (_) {
      /* AsyncPanel renders the error. */
    }
  }

  Future<void> profile() async {
    try {
      final row = await widget.backend.client
          .from('profiles')
          .select('display_name')
          .eq('id', widget.backend.user)
          .single();
      if (!mounted) return;
      var name = row['display_name'] as String;
      await openForm(
        context,
        'Mi perfil',
        [
          textField(
            'Nombre visible',
            name,
            (v) => name = v,
            validator: (value) =>
                requiredText(value) ??
                (value!.trim().length > 80 ? 'Máximo 80 caracteres' : null),
          ),
        ],
        () async {
          await widget.backend.client
              .from('profiles')
              .update({'display_name': name.trim()})
              .eq('id', widget.backend.user);
        },
      );
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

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
        }) as String;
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
                final wide = bounds.maxWidth >= 780;
                final intro = Padding(
                  padding: EdgeInsets.all(wide ? 38 : 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const CompassMark(size: 26, color: butter),
                      const SizedBox(height: 14),
                      Text(
                        'Mis viajes',
                        style: display(wide ? 60 : 40, color: paper),
                      ),
                      const SizedBox(height: 9),
                      const Text(
                        'Tu itinerario, tus gastos y tus compañeros de viaje.',
                        style: TextStyle(
                          color: Color(0xffe0e7dd),
                          height: 1.4,
                          fontSize: 15,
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
                            ),
                          if (!widget.backend.preview) ...[
                            JournalButton.icon(
                              onPressed: create,
                              label: const Text('Crear viaje'),
                              icon: const Icon(Icons.add),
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
                final cover = Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      poster,
                      fit: BoxFit.cover,
                      alignment: const Alignment(-.12, .12),
                      excludeFromSemantics: true,
                    ),
                    Positioned(
                      right: 14,
                      bottom: 12,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: sheet,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.place_outlined,
                                size: 13,
                                color: ember,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Lisboa, Portugal',
                                style: TextStyle(
                                  color: ink,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
                final border = BorderRadius.circular(18);
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 36 : 16,
                    vertical: wide ? 32 : 16,
                  ),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ClipRRect(
                              borderRadius: border,
                              child: ColoredBox(
                                color: ink,
                                child: wide
                                    ? IntrinsicHeight(
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Expanded(
                                              flex: 9,
                                              child: ConstrainedBox(
                                                constraints:
                                                    const BoxConstraints(
                                                      minHeight: 265,
                                                    ),
                                                child: intro,
                                              ),
                                            ),
                                            Expanded(flex: 10, child: cover),
                                          ],
                                        ),
                                      )
                                    : Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          SizedBox(height: 132, child: cover),
                                          intro,
                                        ],
                                      ),
                              ),
                            ),
                            SizedBox(height: wide ? 32 : 20),
                            Container(
                              decoration: const BoxDecoration(
                                border: Border(bottom: BorderSide(color: rule)),
                              ),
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
                            const SizedBox(height: 16),
                            if (trips.isEmpty)
                              Container(
                                decoration: BoxDecoration(
                                  color: sheet,
                                  border: Border.all(color: rule),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                padding: const EdgeInsets.all(24),
                                child: Row(
                                  children: [
                                    const CompassMark(size: 36, color: pine),
                                    const SizedBox(width: 18),
                                    Expanded(
                                      child: Text(
                                        archived
                                            ? 'Todavía no tienes viajes archivados.'
                                            : 'Crea tu primer viaje o acepta una invitación para empezar.',
                                        style: const TextStyle(color: muted),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            for (final trip in trips)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _TripTicket(
                                  trip: trip,
                                  open: () => openTrip(trip['id']),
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

class _TripTicket extends StatelessWidget {
  const _TripTicket({required this.trip, required this.open});
  final RowData trip;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final start = DateTime.parse(trip['start_date']);
    return Material(
      color: sheet,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: rule),
        borderRadius: BorderRadius.circular(13),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open,
        child: IntrinsicHeight(
          child: Row(
            children: [
              Container(
                width: 74,
                padding: const EdgeInsets.symmetric(vertical: 22),
                decoration: const BoxDecoration(
                  color: Color(0xffe8ebdb),
                  border: Border(right: BorderSide(color: rule)),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      DateFormat(
                        'MMM',
                        'es',
                      ).format(start).replaceAll('.', '').toUpperCase(),
                      style: smallLabel,
                    ),
                    Text(DateFormat('dd').format(start), style: display(32)),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(trip['title'], style: display(24)),
                      const SizedBox(height: 5),
                      Text(
                        '${trip['destination']} · ${roleLabel(trip['role'])}',
                        style: const TextStyle(color: muted, fontSize: 14),
                      ),
                      Text(
                        '${dateLabel(trip['start_date'])} – ${dateLabel(trip['end_date'])}',
                        style: const TextStyle(color: muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 15),
                child: Icon(Icons.arrow_forward, size: 20, color: ember),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
