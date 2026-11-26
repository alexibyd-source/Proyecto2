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
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Código de invitación'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Compártelo con ${email.trim()}. Caduca en siete días.'),
              const SizedBox(height: 12),
              SelectableText(code),
            ],
          ),
          actions: [
            JournalButton.link(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cerrar'),
            ),
            JournalButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: code));
                if (context.mounted) {
                  Navigator.pop(context);
                }
              },
              child: const Text('Copiar código'),
            ),
          ],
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

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: access.refresh,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(12),
      children: [
        for (final member in access.members)
          Card(
            child: JournalRow(
              leading: const CompassMark(size: 22, color: pine),
              title: Text(member['profiles']['display_name']),
              subtitle: Text(roleLabel(member['role'])),
              trailing:
                  access.owner && !access.archived && member['role'] != 'owner'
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
            trailing: access.archived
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
          for (final invitation in invitations)
            JournalRow(
              title: Text(invitation['email']),
              subtitle: Text(
                '${roleLabel(invitation['role'])} · ${status(invitation)}\nVence el ${dateLabel(invitation['expires_at'])}',
              ),
              trailing: !access.archived && status(invitation) == 'Pendiente'
                  ? IconButton(
                      tooltip: 'Revocar',
                      icon: const Icon(Icons.cancel_outlined),
                      onPressed: () => revoke(context, invitation),
                    )
                  : null,
            ),
        ],
      ],
    ),
  );
}
