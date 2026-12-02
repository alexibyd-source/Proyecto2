import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/backend.dart';
import '../../../core/widgets/common.dart';

enum AuthMode { signIn, signUp, reset }

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.backend,
    required this.recovery,
    required this.onRecovered,
    this.notice,
  });
  final Backend backend;
  final bool recovery;
  final VoidCallback onRecovered;
  final String? notice;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final form = GlobalKey<FormState>();
  AuthMode mode = AuthMode.signIn;
  String email = '', password = '', name = '';
  String? message;
  bool busy = false;
  bool needsConfirmation = false;

  static const confirmationHelp =
      'Abre el enlace de confirmación en este mismo navegador. Después puedes iniciar sesión con tu correo y contraseña.';

  Future<void> resendConfirmation() async {
    if (busy || validEmail(email) != null) return;
    setState(() => busy = true);
    try {
      await widget.backend.client.auth.resend(
        email: email.trim(),
        type: OtpType.signup,
        emailRedirectTo: authRedirect,
      );
      if (mounted) setState(() => message = confirmationHelp);
    } catch (error) {
      if (mounted) setState(() => message = errorText(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void changeMode(AuthMode next) => setState(() {
    mode = next;
    message = null;
  });

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    form.currentState!.save();
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      message = null;
    });
    final auth = widget.backend.client.auth;
    try {
      if (widget.recovery) {
        await auth.updateUser(UserAttributes(password: password));
        if (mounted) widget.onRecovered();
      } else {
        switch (mode) {
          case AuthMode.signIn:
            await auth.signInWithPassword(
              email: email.trim(),
              password: password,
            );
          case AuthMode.signUp:
            final response = await auth.signUp(
              email: email.trim(),
              password: password,
              data: {'display_name': name.trim()},
              emailRedirectTo: authRedirect,
            );
            if (mounted && response.session == null) {
              setState(() {
                mode = AuthMode.signIn;
                needsConfirmation = true;
                message = confirmationHelp;
              });
            }
          case AuthMode.reset:
            await auth.resetPasswordForEmail(
              email.trim(),
              redirectTo: authRedirect,
            );
            if (mounted) {
              setState(
                () => message = 'Si existe una cuenta, recibirás un correo para recuperar el acceso.',
              );
            }
        }
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          needsConfirmation =
              error is AuthException && error.code == 'email_not_confirmed';
          message = errorText(error);
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final action = widget.recovery
        ? 'Cambiar contraseña'
        : switch (mode) {
            AuthMode.signIn => 'Iniciar sesión',
            AuthMode.signUp => 'Crear cuenta',
            AuthMode.reset => 'Enviar correo',
          };
    final heading = widget.recovery
        ? 'Nueva contraseña'
        : switch (mode) {
            AuthMode.signIn => 'Iniciar sesión',
            AuthMode.signUp => 'Crear cuenta',
            AuthMode.reset => 'Recuperar acceso',
          };
    final description = widget.recovery
        ? 'Elige una nueva contraseña para tu cuenta.'
        : switch (mode) {
            AuthMode.signIn => 'Accede a tus viajes compartidos.',
            AuthMode.signUp =>
              'Crea tu cuenta para organizar un viaje en grupo.',
            AuthMode.reset => 'Recibe un enlace de recuperación en tu correo.',
          };
    final inputs = Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          TravelReveal(
            key: ValueKey(heading),
            milliseconds: 220,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(heading, style: display(42)),
                const SizedBox(height: 9),
                Text(
                  description,
                  style: const TextStyle(
                    color: muted,
                    fontSize: 16,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          if (!widget.recovery && mode == AuthMode.signUp) ...[
            KeyedSubtree(
              key: const ValueKey('name'),
              child: textField(
                'Nombre visible',
                name,
                (v) => name = v,
                validator: (v) =>
                    requiredText(v) ??
                    ((v?.trim().length ?? 0) > 80
                        ? 'Máximo 80 caracteres'
                        : null),
              ),
            ),
            const SizedBox(height: 15),
          ],
          if (!widget.recovery) ...[
            KeyedSubtree(
              key: const ValueKey('email'),
              child: textField(
                'Correo electrónico',
                email,
                (v) => email = v,
                validator: validEmail,
                keyboard: TextInputType.emailAddress,
              ),
            ),
            const SizedBox(height: 15),
          ],
          if (widget.recovery || mode != AuthMode.reset) ...[
            KeyedSubtree(
              key: ValueKey(mode),
              child: textField(
                widget.recovery ? 'Nueva contraseña' : 'Contraseña',
                null,
                (v) => password = v,
                secret: true,
                validator: !widget.recovery && mode == AuthMode.signIn
                    ? requiredText
                    : validPassword,
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (busy) const LinearProgressIndicator(),
          if (message != null || widget.notice != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(message ?? widget.notice!),
            ),
          JournalButton.icon(
            onPressed: busy ? null : submit,
            icon: const Icon(Icons.arrow_forward),
            label: Text(action),
          ),
          if (!widget.recovery && mode == AuthMode.signIn) ...[
            if (needsConfirmation)
              JournalButton.link(
                onPressed: busy ? null : resendConfirmation,
                child: Text('Reenviar enlace a ${email.trim()}'),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: JournalButton.link(
                onPressed: busy ? null : () => changeMode(AuthMode.reset),
                child: const Text('Recuperar contraseña'),
              ),
            ),
            const Divider(height: 23),
            JournalButton.outline(
              onPressed: busy ? null : () => changeMode(AuthMode.signUp),
              icon: const Icon(Icons.person_add_alt_outlined),
              label: const Text('Crear cuenta'),
            ),
          ] else if (!widget.recovery)
            JournalButton.link(
              onPressed: busy ? null : () => changeMode(AuthMode.signIn),
              child: const Text('Volver al inicio de sesión'),
            ),
        ],
      ),
    );
    return Scaffold(
      appBar: const Masthead(),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 840;
            final panel = Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: EdgeInsets.all(wide ? 26 : 17),
                child: inputs,
              ),
            );
            final content = wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        flex: 6,
                        child: TravelReveal(
                          child: Postcard(
                            height: (box.maxHeight * .59).clamp(310, 475),
                          ),
                        ),
                      ),
                      const SizedBox(width: 30),
                      Expanded(flex: 4, child: panel),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Image.asset(
                          poster,
                          height: box.maxHeight < 440 ? 80 : 145,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, .22),
                          excludeFromSemantics: true,
                        ),
                      ),
                      const SizedBox(height: 14),
                      panel,
                    ],
                  );
            return Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: wide ? 40 : 20,
                  vertical: wide ? 44 : 20,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 1120 : 480),
                  child: content,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
