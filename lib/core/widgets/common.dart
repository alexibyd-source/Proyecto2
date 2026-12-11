import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../services/backend.dart';
import 'journal.dart';
export 'journal.dart';
export 'travel_glass.dart';

const activityCategories = [
  'transporte',
  'alojamiento',
  'comida',
  'visita',
  'tiempo libre',
];
String roleLabel(String role) => switch (role) {
  'owner' => 'Propietario',
  'editor' => 'Editor',
  _ => 'Lector',
};
String dateLabel(String value) =>
    DateFormat('d MMM y', 'es').format(DateTime.parse(value).toLocal());
String dateKey(DateTime day) => DateFormat('yyyy-MM-dd').format(day);
String money(int cents) {
  final digits = NumberFormat.decimalPattern('es_ES')
      .format(cents.abs() ~/ 100);
  final decimals = (cents.abs() % 100).toString().padLeft(2, '0');
  return '${cents < 0 ? '−' : ''}$digits,$decimals €';
}

String? requiredText(String? value) =>
    value == null || value.trim().isEmpty ? 'Completa este campo' : null;
String? validEmail(String? value) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value?.trim() ?? '')
    ? null
    : 'Introduce un correo válido';
String? validPassword(String? value) =>
    (value?.length ?? 0) < 6 ? 'Usa al menos 6 caracteres' : null;

InputDecoration field(String label) => InputDecoration(labelText: label);

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

const _reidentifyLabel = 'Volver a iniciar sesión';

Future<void> _reidentify(BuildContext context) async {
  try {
    await const Backend().client.auth.signOut();
  } catch (failure) {
    if (context.mounted) showMessage(context, errorText(failure));
  }
}

void showOperationError(BuildContext context, Object error) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(
    SnackBar(
      content: Text(errorText(error)),
      action: expiredSession(error)
          ? SnackBarAction(
              label: _reidentifyLabel,
              onPressed: () => unawaited(_reidentify(messenger.context)),
            )
          : null,
    ),
  );
}

Widget emptyList(IconData icon, String message) => ListView(
  children: [
    const SizedBox(height: 55),
    Icon(icon, size: 44),
    const SizedBox(height: 12),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Text(message, textAlign: TextAlign.center),
    ),
  ],
);

class ReidentifyButton extends StatelessWidget {
  const ReidentifyButton({super.key});

  @override
  Widget build(BuildContext context) => JournalButton.link(
    onPressed: () => _reidentify(context),
    child: const Text(_reidentifyLabel),
  );
}

const panelTimeout = Duration(seconds: 18);

class LoadingPanel extends StatelessWidget {
  const LoadingPanel({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.travelColors;
    return Semantics(
      liveRegion: true,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Text(message, style: TextStyle(color: colors.onSurfaceVariant)),
          const SizedBox(height: 10),
          ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final width in [.68, .47, .58])
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(11),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FractionallySizedBox(
                                  widthFactor: width,
                                  child: Container(
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: colors.surfaceContainerHigh,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                FractionallySizedBox(
                                  widthFactor: width * .65,
                                  child: Container(
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: colors.surfaceContainerHigh,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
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
          ),
        ],
      ),
    );
  }
}

class AsyncPanel<T> extends StatelessWidget {
  const AsyncPanel({
    super.key,
    required this.future,
    required this.retry,
    required this.content,
    this.loadingLabel = 'Cargando…',
    this.errorLabel = 'No se pudo cargar el contenido',
  });
  final Future<T> future;
  final VoidCallback retry;
  final Widget Function(T) content;
  final String loadingLabel, errorLabel;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting &&
          !snapshot.hasData) {
        return LoadingPanel(message: loadingLabel);
      }
      if (snapshot.hasError) {
        final failure = snapshot.error!;
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.cloud_off_outlined,
                    size: 33,
                    color: context.travelColors.onSurfaceVariant,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    errorLabel,
                    textAlign: TextAlign.center,
                    style: display(25),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    failure is TimeoutException
                        ? 'La conexión está tardando más de lo habitual.'
                        : errorText(failure),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 13),
                  if (expiredSession(failure))
                    const ReidentifyButton()
                  else
                    JournalButton.icon(
                      onPressed: retry,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Reintentar'),
                    ),
                ],
              ),
            ),
          ),
        );
      }
      return content(snapshot.data as T);
    },
  );
}

class EditForm extends StatefulWidget {
  const EditForm({
    super.key,
    required this.title,
    required this.fields,
    required this.save,
    this.progress,
  });
  final String title;
  final List<Widget> fields;
  final Future<void> Function() save;
  final ValueNotifier<double?>? progress;

  @override
  State<EditForm> createState() => _EditFormState();
}

class _EditFormState extends State<EditForm> {
  final form = GlobalKey<FormState>();
  bool busy = false;
  Object? error;

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    form.currentState!.save();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.save();
      if (mounted) Navigator.pop(context, true);
    } catch (failure) {
      if (mounted) setState(() => error = failure);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: const Masthead(back: true),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Form(
              key: form,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: Text(widget.title, style: display(34)),
                    ),
                    for (final input in widget.fields)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: IgnorePointer(ignoring: busy, child: input),
                      ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          errorText(error!),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    if (busy && widget.progress != null)
                      ValueListenableBuilder(
                        valueListenable: widget.progress!,
                        builder: (context, value, child) => Column(
                          children: [
                            LinearProgressIndicator(value: value),
                            const SizedBox(height: 8),
                            Text(
                              value == null
                                  ? 'Preparando archivo…'
                                  : 'Subida ${(value * 100).round()} %',
                            ),
                          ],
                        ),
                      ),
                    if (busy && widget.progress == null)
                      const LinearProgressIndicator(),
                    if (error != null && expiredSession(error!))
                      const ReidentifyButton()
                    else
                      JournalButton(
                        onPressed: busy ? null : submit,
                        child: Text(error == null ? 'Guardar' : 'Reintentar'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<bool> openForm(
  BuildContext context,
  String title,
  List<Widget> fields,
  Future<void> Function() save, {
  ValueNotifier<double?>? progress,
}) async =>
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditForm(
          title: title,
          fields: fields,
          save: save,
          progress: progress,
        ),
      ),
    ) ??
    false;

TextFormField textField(
  String label,
  String? initial,
  ValueChanged<String> save, {
  String? Function(String?)? validator,
  int lines = 1,
  TextInputType? keyboard,
  bool secret = false,
}) => TextFormField(
  initialValue: initial,
  decoration: field(label),
  onSaved: (value) => save(value ?? ''),
  validator: validator,
  maxLines: lines,
  keyboardType: keyboard,
  obscureText: secret,
);

FormField<String> selectField(
  String label,
  String? initial,
  Map<String, String> options,
  ValueChanged<String?> change, {
  String? Function(String?)? validator,
}) => FormField<String>(
  initialValue: initial,
  validator: validator,
  builder: (state) => Semantics(
    button: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: () async {
        final value = await showModalBottomSheet<String>(
          context: state.context,
          backgroundColor: state.context.travelColors.surface,
          useSafeArea: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          builder: (context) => ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
                  child: Row(
                    children: [
                      Expanded(child: Text(label, style: display(27))),
                      JournalIcon(
                        icon: const Icon(Icons.close),
                        tooltip: 'Cerrar',
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 18),
                    children: [
                      for (final entry in options.entries)
                        Semantics(
                          selected: state.value == entry.key,
                          child: JournalRow(
                            title: Text(entry.value),
                            trailing: state.value == entry.key
                                ? Icon(
                                    Icons.check,
                                    color: context.travelColors.primary,
                                  )
                                : null,
                            onTap: () => Navigator.pop(context, entry.key),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
        if (value != null && state.mounted) {
          state.didChange(value);
          change(value);
        }
      },
      child: InputDecorator(
        decoration: field(label).copyWith(
          errorText: state.errorText,
          suffixIcon: Icon(
            Icons.expand_more,
            color: state.context.travelColors.primary,
          ),
        ),
        child: Text(
          options[state.value] ?? 'Seleccionar',
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ),
  ),
);

class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.initial,
    required this.save,
    this.validate,
    this.first,
    this.last,
  });
  final String label;
  final DateTime initial;
  final ValueChanged<DateTime> save;
  final String? Function(DateTime?)? validate;
  final DateTime? first;
  final DateTime? last;

  @override
  Widget build(BuildContext context) => FormField<DateTime>(
    initialValue: initial,
    validator: validate,
    builder: (state) => InkWell(
      onTap: () async {
        final value = await showDatePicker(
          context: context,
          initialDate: state.value,
          firstDate: first ?? DateTime(1900),
          lastDate: last ?? DateTime(2200),
        );
        if (value != null && state.mounted) {
          state.didChange(value);
          save(value);
        }
      },
      child: InputDecorator(
        decoration: field(label).copyWith(
          errorText: state.errorText,
          suffixIcon: const Icon(Icons.calendar_month),
        ),
        child: Text(dateLabel(dateKey(state.value!))),
      ),
    ),
  );
}

class TimeField extends StatelessWidget {
  const TimeField({
    super.key,
    required this.label,
    this.initial,
    required this.save,
    this.validate,
    this.optional = false,
  });
  final String label;
  final TimeOfDay? initial;
  final ValueChanged<TimeOfDay?> save;
  final String? Function(TimeOfDay?)? validate;
  final bool optional;

  @override
  Widget build(BuildContext context) => FormField<TimeOfDay>(
    initialValue: initial,
    validator: validate,
    builder: (state) => InkWell(
      onTap: () async {
        final value = await showTimePicker(
          context: context,
          initialTime: state.value ?? TimeOfDay.now(),
        );
        if (value != null && state.mounted) {
          state.didChange(value);
          save(value);
        }
      },
      child: InputDecorator(
        decoration: field(label).copyWith(
          errorText: state.errorText,
          suffixIcon: optional && state.value != null
              ? IconButton(
                  tooltip: 'Quitar hora',
                  onPressed: () {
                    state.didChange(null);
                    save(null);
                  },
                  icon: const Icon(Icons.clear),
                )
              : const Icon(Icons.schedule),
        ),
        child: Text(
          state.value == null ? 'Seleccionar hora' : timeKey(state.value!),
        ),
      ),
    ),
  );
}

TimeOfDay parseTime(String value) => TimeOfDay(
  hour: int.parse(value.substring(0, 2)),
  minute: int.parse(value.substring(3, 5)),
);
String timeKey(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

Future<bool> confirmDelete(BuildContext context, String subject) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Eliminar $subject'),
        content: const Text('Esta acción es permanente.'),
        actions: [
          JournalButton.link(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          JournalButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    ) ??
    false;
