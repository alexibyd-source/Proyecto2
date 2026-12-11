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
  bool showPassword = false;

  @override
  void initState() {
    super.initState();
    if (widget.backend.preview) {
      email = widget.backend.userEmail ?? '';
      name = 'Lucía Santos';
    }
  }

  static const confirmationHelp =
      'Abre el enlace de confirmación en este mismo navegador. Después puedes iniciar sesión con tu correo y contraseña.';

  Future<void> resendConfirmation() async {
    if (busy || validEmail(email) != null) return;
    if (widget.backend.preview) {
      setState(() => message = 'Reenvío simulado para ${email.trim()}.');
      return;
    }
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
    showPassword = false;
  });

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    form.currentState!.save();
    FocusScope.of(context).unfocus();
    if (showPassword) setState(() => showPassword = false);
    if (widget.backend.preview) {
      if (widget.recovery || mode == AuthMode.signIn) {
        widget.onRecovered();
      } else if (mode == AuthMode.signUp) {
        setState(() {
          mode = AuthMode.signIn;
          needsConfirmation = true;
          message = 'Registro simulado para ${email.trim()}.';
        });
      } else {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (context) => AuthScreen(
              backend: widget.backend,
              recovery: true,
              notice: 'Enlace de recuperación simulado para ${email.trim()}.',
              onRecovered: () => Navigator.of(context).pop(),
            ),
          ),
        );
      }
      return;
    }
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
                  style: TextStyle(
                    color: context.travelColors.onSurfaceVariant,
                    fontSize: 16,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          if (widget.notice != null && message == null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Semantics(liveRegion: true, child: Text(widget.notice!)),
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
              child: TextFormField(
                initialValue: widget.backend.preview ? 'ViajeDemo2030!' : null,
                decoration: InputDecoration(
                  labelText: widget.recovery
                      ? 'Nueva contraseña'
                      : 'Contraseña',
                  suffixIcon: IconButton(
                    tooltip: showPassword
                        ? 'Ocultar contraseña'
                        : 'Mostrar contraseña',
                    onPressed: () =>
                        setState(() => showPassword = !showPassword),
                    icon: Icon(
                      showPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
                onSaved: (value) => password = value ?? '',
                obscureText: !showPassword,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => submit(),
                validator: !widget.recovery && mode == AuthMode.signIn
                    ? requiredText
                    : validPassword,
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (busy) const LinearProgressIndicator(),
          if (message != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(message!),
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
      appBar: Masthead(back: widget.backend.preview),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 840;
            final panel = Material(
              color: context.travelColors.surface,
              borderRadius: BorderRadius.circular(26),
              child: Padding(
                padding: EdgeInsets.all(wide ? 36 : 20),
                child: AnimatedSize(
                  alignment: Alignment.topCenter,
                  duration: travelMotion(context, 240),
                  curve: Curves.easeOutCubic,
                  child: inputs,
                ),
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
                            height: (box.maxHeight * .68).clamp(340, 540),
                          ),
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(flex: 4, child: panel),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Postcard(height: box.maxHeight < 440 ? 86 : 143),
                      const SizedBox(height: 12),
                      panel,
                    ],
                  );
            return TravelBackdrop(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 34 : 14,
                    vertical: wide ? 30 : 14,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 1120 : 480),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0x24ffffff),
                        border: Border.all(color: const Color(0x3cffffff)),
                        borderRadius: BorderRadius.circular(34),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x37102733),
                            blurRadius: 46,
                            offset: Offset(0, 20),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(wide ? 14 : 8),
                        child: content,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
