import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/services/backend.dart';
import '../../../core/widgets/common.dart';
import '../../trips/presentation/trip_screen.dart';

const inviteRoles = {'editor': 'Editor', 'reader': 'Lector'};

class Members extends StatelessWidget {
  const Members({super.key, required this.access, required this.invitations});
  final TripAccess access;
  final List<RowData> invitations;
  bool get _canManage => access.owner && !access.backend.preview;

  String status(RowData invite) {
    if (invite['used_at'] != null) return 'Utilizada';
    if (invite['revoked_at'] != null) return 'Revocada';
    return DateTime.parse(invite['expires_at']).isAfter(DateTime.now())
        ? 'Pendiente'
        : 'Caducada';
  }

  Future<void> invite(BuildContext context) async {
    var email = '', role = 'editor', code = '';
    final saved = await openForm(
      context,
      'Nueva invitación',
      [
        textField(
          'Correo del invitado',
          null,
          (v) => email = v,
          validator: validEmail,
          keyboard: TextInputType.emailAddress,
        ),
        selectField('Rol', role, inviteRoles, (v) => role = v!),
      ],
      () async {
        code = await access.rpc('create_invitation', {
          'p_email': email,
          'p_role': role,
        }) as String;
      },
    );
    if (saved && context.mounted) {
      var copied = false;
      var copyFailed = false;
      final shortCode = code.length == 6;
      await showDialog<void>(
        context: context,
        builder: (_) => StatefulBuilder(
          builder: (context, update) => AlertDialog(
            scrollable: true,
            title: const Text(
              'Código de invitación',
              textAlign: TextAlign.center,
            ),
            content: SizedBox(
              width: 340,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Compártelo con ${email.trim()}. Caduca en siete días.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      border: Border.all(
                        color: context.travelColors.outlineVariant,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SelectableText(
                      code,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.travelColors.onSurface,
                        fontSize: shortCode ? 34 : 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: shortCode ? 4 : 0,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  JournalButton.icon(
                    icon: Icon(copied ? Icons.check : Icons.copy_outlined),
                    label: Text(copied ? 'Código copiado' : 'Copiar código'),
                    onPressed: () async {
                      var success = false;
                      try {
                        await Clipboard.setData(ClipboardData(text: code));
                        success = true;
                      } on PlatformException {
                        // El código sigue disponible para seleccionarlo manualmente.
                      }
                      if (context.mounted) {
                        update(() {
                          copied = success;
                          copyFailed = !success;
                        });
                      }
                    },
                  ),
                  if (copied || copyFailed)
                    Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          copied ? 'Guardado en el portapapeles.' : 'No se pudo copiar. Puedes seleccionar el código.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              JournalButton.link(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cerrar'),
              ),
            ],
          ),
        ),
      );
      await access.refresh();
    }
  }

  Future<void> role(BuildContext context, RowData member) async {
    var selected = member['role'] as String;
    if (await openForm(
      context,
      'Cambiar rol',
      [selectField('Rol', selected, inviteRoles, (v) => selected = v!)],
      () async {
        await access.rpc('change_member_role', {
          'p_user': member['user_id'],
          'p_role': selected,
        });
      },
    )) {
      await access.refresh();
    }
  }

  Future<void> revoke(BuildContext context, RowData invite) async {
    if (await openForm(
      context,
      'Revocar invitación',
      [Text('La invitación pendiente de ${invite['email']} quedará revocada.')],
      () async {
        await access.rpc('revoke_invitation', {'p_id': invite['id']});
      },
    )) {
      await access.refresh();
    }
  }

  Widget invitationGroup(
    BuildContext context, {
    required String title,
    required IconData icon,
    required List<({RowData row, String status})> entries,
    bool pending = false,
  }) => Card(
    clipBehavior: Clip.antiAlias,
    child: ExpansionTile(
      key: PageStorageKey((access.trip['id'], title)),
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(
        entries.length == 1 ? '1 invitación' : '${entries.length} invitaciones',
      ),
      children: [
        for (final entry in entries) ...[
          const Divider(height: 1),
          JournalRow(
            title: Text(entry.row['email']),
            subtitle: Text(
              '${roleLabel(entry.row['role'])} · ${entry.status}'
              '${pending ? '\nVence el ${dateLabel(entry.row['expires_at'])}' : ''}',
            ),
            trailing: pending && _canManage && !access.archived
                ? IconButton(
                    tooltip: 'Revocar',
                    icon: const Icon(Icons.cancel_outlined),
                    onPressed: () => revoke(context, entry.row),
                  )
                : null,
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final pending = <({RowData row, String status})>[];
    final history = <({RowData row, String status})>[];
    for (final row in invitations) {
      final entry = (row: row, status: status(row));
      (entry.status == 'Pendiente' ? pending : history).add(entry);
    }

    return RefreshIndicator(
      onRefresh: access.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        children: [
          for (final member in access.members)
            Card(
              child: JournalRow(
                leading: const Icon(Icons.person_outline),
                title: Text(member['profiles']['display_name']),
                subtitle: Text(roleLabel(member['role'])),
                trailing:
                    _canManage && !access.archived && member['role'] != 'owner'
                    ? IconButton(
                        onPressed: () => role(context, member),
                        icon: const Icon(Icons.manage_accounts),
                        tooltip: 'Cambiar rol',
                      )
                    : null,
              ),
            ),
          if (access.owner) ...[
            const Divider(height: 30),
            JournalRow(
              title: const Text('Invitaciones'),
              trailing: access.archived || !_canManage
                  ? null
                  : JournalButton(
                      onPressed: () => invite(context),
                      child: const Text('Invitar'),
                    ),
            ),
            if (invitations.isEmpty)
              const JournalRow(
                title: Text('Todavía no has creado invitaciones.'),
              ),
            if (pending.isNotEmpty)
              invitationGroup(
                context,
                title: 'Pendientes',
                icon: Icons.mail_outline,
                entries: pending,
                pending: true,
              ),
            if (history.isNotEmpty)
              invitationGroup(
                context,
                title: 'Historial',
                icon: Icons.history,
                entries: history,
              ),
          ],
        ],
      ),
    );
  }
}
