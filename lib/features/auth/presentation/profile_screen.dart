import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/backend.dart';
import '../../../core/widgets/common.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.backend});

  final Backend backend;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final nameForm = GlobalKey<FormState>();
  late Future<String> profile = loadName();
  String? savedName;
  String? draftName;
  Object? failure;
  bool busy = false;

  GoTrueClient get auth => widget.backend.client.auth;

  Future<String> loadName() =>
      widget.backend.profileName().timeout(panelTimeout);

  Future<void> runAction(
    Future<void> Function() action, {
    String? success,
  }) async {
    if (busy) return;
    setState(() {
      busy = true;
      failure = null;
    });
    try {
      await action();
      if (mounted && success != null) showMessage(context, success);
    } catch (error) {
      if (mounted) setState(() => failure = error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> saveName() async {
    if (busy || !nameForm.currentState!.validate()) return;
    final name = draftName!.trim();
    await runAction(() async {
      await widget.backend.client
          .from('profiles')
          .update({'display_name': name})
          .eq('id', widget.backend.user)
          .select('display_name')
          .single();
      if (mounted) setState(() => savedName = name);
    }, success: 'Nombre guardado.');
  }

  Future<void> changeEmail(String currentEmail) async {
    var newEmail = '';
    final requested = await openForm(
      context,
      'Cambiar correo',
      [
        Text('Correo actual: $currentEmail'),
        textField(
          'Nuevo correo',
          null,
          (value) => newEmail = value.trim(),
          keyboard: TextInputType.emailAddress,
          validator: (value) =>
              validEmail(value) ??
              (value!.trim().toLowerCase() == currentEmail.toLowerCase()
                  ? 'Introduce un correo diferente'
                  : null),
        ),
      ],
      () async {
        await auth.updateUser(
          UserAttributes(email: newEmail),
          emailRedirectTo: authRedirect,
        );
      },
    );
    if (!mounted || !requested) return;
    setState(() {});
    showMessage(
      context,
      'Revisa ambos buzones y sigue los pasos de confirmación.',
    );
  }

  Future<void> confirmAction({
    required String title,
    required String message,
    required String label,
    required Future<void> Function() action,
    String? success,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(label),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      await runAction(action, success: success);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const Masthead(back: true),
    body: SafeArea(
      top: false,
      child: AsyncPanel(
        future: profile,
        loadingLabel: 'Cargando tu perfil…',
        errorLabel: 'No se pudo cargar tu perfil',
        retry: () => setState(() {
          profile = loadName();
        }),
        content: (initialName) {
          final name = savedName ?? initialName;
          final email = widget.backend.userEmail;
          final readOnly = widget.backend.preview || busy;
          final initials = name
              .trim()
              .split(RegExp(r'\s+'))
              .take(2)
              .map((word) => word.characters.first.toUpperCase())
              .join();
          final personal = _ProfileSection(
            title: 'Datos personales',
            children: [
              const Text('Tus compañeros de viaje verán este nombre.'),
              const SizedBox(height: 16),
              Form(
                key: nameForm,
                child: TextFormField(
                  initialValue: initialName,
                  enabled: !readOnly,
                  decoration: field('Nombre visible'),
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  validator: (value) =>
                      requiredText(value) ??
                      (value!.trim().length > 80
                          ? 'Máximo 80 caracteres'
                          : null),
                  onChanged: (value) => setState(() => draftName = value),
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: JournalButton.icon(
                  icon: const Icon(Icons.check),
                  label: const Text('Guardar nombre'),
                  onPressed:
                      readOnly || draftName == null || draftName!.trim() == name
                      ? null
                      : saveName,
                ),
              ),
            ],
          );
          final access = _ProfileSection(
            title: 'Acceso y sesión',
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.alternate_email),
                title: const Text('Correo de acceso'),
                subtitle: Text(email ?? 'Correo no disponible'),
                trailing: const Icon(Icons.chevron_right),
                onTap: email == null || readOnly
                    ? null
                    : () => changeEmail(email),
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.lock_outline),
                title: const Text('Cambiar contraseña'),
                subtitle: const Text('Solicita un enlace por correo.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: email == null || readOnly
                    ? null
                    : () => confirmAction(
                        title: 'Cambiar contraseña',
                        message:
                            'Enviaremos un enlace a $email. Ábrelo en este mismo navegador o dispositivo.',
                        label: 'Enviar enlace',
                        action: () => auth.resetPasswordForEmail(
                          email,
                          redirectTo: authRedirect,
                        ),
                        success: 'Enlace enviado. Revisa tu correo.',
                      ),
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.logout, color: context.travelColors.error),
                title: Text(
                  'Cerrar sesión',
                  style: TextStyle(color: context.travelColors.error),
                ),
                subtitle: const Text('En este dispositivo.'),
                onTap: readOnly
                    ? null
                    : () => confirmAction(
                        title: 'Cerrar sesión',
                        message: 'Tendrás que iniciar sesión para volver a tus viajes en este dispositivo.',
                        label: 'Cerrar sesión',
                        action: () => auth.signOut(scope: SignOutScope.local),
                      ),
              ),
            ],
          );
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 28, 16, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Mi perfil', style: display(36)),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: navy,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 27,
                            backgroundColor: butter,
                            foregroundColor: navy,
                            child: Text(
                              initials,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              name,
                              style: display(28, color: onDark),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (busy) const LinearProgressIndicator(),
                    if (failure case final error?) ...[
                      Text(
                        errorText(error),
                        style: TextStyle(color: context.travelColors.error),
                      ),
                      if (expiredSession(error)) const ReidentifyButton(),
                      const SizedBox(height: 12),
                    ],
                    LayoutBuilder(
                      builder: (context, constraints) =>
                          constraints.maxWidth >= 680
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: personal),
                                const SizedBox(width: 16),
                                Expanded(child: access),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                personal,
                                const SizedBox(height: 16),
                                access,
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _ProfileSection extends StatelessWidget {
  const _ProfileSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    color: context.travelColors.surface,
    shape: RoundedRectangleBorder(
      side: BorderSide(color: context.travelColors.outlineVariant),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: display(24)),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    ),
  );
}
