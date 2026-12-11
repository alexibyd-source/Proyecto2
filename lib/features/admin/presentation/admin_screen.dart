import 'package:material_ui/material_ui.dart';

import '../../../core/services/backend.dart';
import '../../../core/widgets/common.dart';

enum _AdminSection {
  summary('Resumen', 'admin_summary'),
  users('Usuarios', 'admin_list_users'),
  trips('Viajes', 'admin_list_trips');

  const _AdminSection(this.label, this.rpc);
  final String label, rpc;
}

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, required this.backend});

  final Backend backend;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  static const _pageSize = 25;
  final _search = TextEditingController();
  var _section = _AdminSection.summary;
  var _query = '';
  var _offset = 0;
  var _busy = false;
  late Future<dynamic> _data = _load();

  Future<dynamic> _load() => widget.backend.rpc(
    _section.rpc,
    _section == _AdminSection.summary
        ? {}
        : {'p_search': _query, 'p_offset': _offset},
  );

  void _refresh() => setState(() => _data = _load());

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _confirm(
    String action,
    String target,
    Future<String?> Function() operation,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(action),
          content: Text(target),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      final warning = await operation();
      if (!mounted) return;
      _refresh();
      showMessage(context, warning ?? 'Cambio guardado.');
    } catch (error) {
      if (mounted) showOperationError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _user(RowData row) {
    final self = row['id'] == widget.backend.user;
    final blocked = row['blocked'] == true;
    final admin = row['superadmin'] == true;
    final email = row['email'] as String?;
    final name = row['display_name'] as String? ?? email ?? 'Cuenta sin nombre';
    final accessAction = blocked
        ? 'Desbloquear inicio de sesión'
        : 'Bloquear inicio de sesión';
    final roleAction = admin
        ? 'Revocar acceso de superadmin'
        : 'Conceder acceso de superadmin';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: Theme.of(context).textTheme.titleMedium),
            if (email != null && name != email) Text(email),
            Text(
              blocked
                  ? 'Inicio de sesión bloqueado'
                  : row['confirmed'] == true
                  ? 'Cuenta confirmada'
                  : 'Pendiente de confirmación',
            ),
            if (admin) Text(self ? 'Superadmin · tu cuenta' : 'Superadmin'),
            if (!self)
              Wrap(
                spacing: 8,
                children: [
                  if (!admin)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => _confirm(accessAction, name, () async {
                              final result = await widget
                                  .backend
                                  .client
                                  .functions
                                  .invoke(
                                    'admin-accounts',
                                    body: {
                                      'userId': row['id'],
                                      'block': !blocked,
                                    },
                                  );
                              return (result.data as RowData)['auditSaved'] ==
                                      true
                                  ? null
                                  : 'Cuenta actualizada. No se pudo guardar la acción en el historial.';
                            }),
                      child: Text(accessAction),
                    ),
                  if (admin || (!blocked && row['confirmed'] == true))
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => _confirm(roleAction, name, () async {
                              await widget.backend.rpc('admin_set_superadmin', {
                                'p_user': row['id'],
                                'p_enable': !admin,
                              });
                              return null;
                            }),
                      child: Text(roleAction),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _trip(RowData row) {
    final archived = row['archived_at'] != null;
    final action = archived ? 'Reactivar viaje' : 'Archivar viaje';
    final title = row['title'] as String;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            Text(
              '${row['destination']} · ${row['members']} participantes · ${archived ? 'Archivado' : 'Activo'}',
            ),
            if (row['owner_name'] != null)
              Text('Propietario · ${row['owner_name']}'),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _confirm(action, title, () async {
                      await widget.backend.rpc('admin_archive_trip', {
                        'p_trip': row['id'],
                        'p_archive': !archived,
                      });
                      return null;
                    }),
              child: Text(action),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summary(RowData summary) {
    const labels = {
      'users': 'Usuarios',
      'active_trips': 'Viajes activos',
      'archived_trips': 'Viajes archivados',
      'expenses': 'Gastos registrados',
    };
    const actions = {
      'trip_archived': 'Viaje archivado',
      'trip_reactivated': 'Viaje reactivado',
      'admin_granted': 'Acceso de superadmin concedido',
      'admin_revoked': 'Acceso de superadmin revocado',
      'user_blocked': 'Inicio de sesión bloqueado',
      'user_unblocked': 'Inicio de sesión desbloqueado',
    };
    final activity = (summary['activity'] as List).cast<RowData>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final item in labels.entries)
              Chip(label: Text('${item.value} · ${summary[item.key]}')),
          ],
        ),
        const SizedBox(height: 24),
        Text('Historial de administración', style: display(25)),
        if (activity.isEmpty)
          const Text('Todavía no hay acciones registradas.'),
        for (final row in activity)
          JournalRow(
            title: Text(actions[row['action']] ?? 'Cambio administrativo'),
            subtitle: Text(
              '${row['actor_name'] ?? 'Superadmin'} · ${dateLabel(row['created_at'])}\n'
              '${row['target_id']}',
            ),
          ),
      ],
    );
  }

  void _changePage(int offset) {
    _offset = offset;
    _refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const Masthead(back: true),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 950),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Administración', style: display(35)),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final section in _AdminSection.values)
                        ChoiceChip(
                          label: Text(section.label),
                          selected: _section == section,
                          onSelected: _busy
                              ? null
                              : (_) {
                                  if (_section == section) return;
                                  _section = section;
                                  _search.clear();
                                  _query = '';
                                  _changePage(0);
                                },
                        ),
                    ],
                  ),
                  if (_section != _AdminSection.summary)
                    TextField(
                      controller: _search,
                      enabled: !_busy,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: _section == _AdminSection.users
                            ? 'Busca por nombre o correo'
                            : 'Busca por título o destino',
                        suffixIcon: IconButton(
                          tooltip: 'Buscar',
                          icon: const Icon(Icons.search),
                          onPressed: _busy
                              ? null
                              : () {
                                  _query = _search.text.trim();
                                  _changePage(0);
                                },
                        ),
                      ),
                      onSubmitted: (value) {
                        _query = value.trim();
                        _changePage(0);
                      },
                    ),
                ],
              ),
            ),
            Expanded(
              child: AsyncPanel<dynamic>(
                future: _data,
                retry: _refresh,
                errorLabel: 'No se pudo cargar la consola de administración',
                content: (value) {
                  final rows = value is List
                      ? value.cast<RowData>()
                      : <RowData>[];
                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      if (_section == _AdminSection.summary)
                        _summary(value as RowData)
                      else ...[
                        if (rows.isEmpty)
                          const Text('No hay resultados en esta página.'),
                        for (final row in rows)
                          _section == _AdminSection.users
                              ? _user(row)
                              : _trip(row),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (_offset > 0)
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => _changePage(_offset - _pageSize),
                                child: const Text('Anterior'),
                              ),
                            if (rows.length == _pageSize)
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => _changePage(_offset + _pageSize),
                                child: const Text('Siguiente'),
                              ),
                          ],
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
