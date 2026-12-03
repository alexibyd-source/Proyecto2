import 'package:material_ui/material_ui.dart';

import '../../../core/services/backend.dart';
import '../../../core/widgets/common.dart';
import '../../trips/presentation/trip_screen.dart';
import '../domain/money.dart';

const expenseCategories = [
  'transporte',
  'alojamiento',
  'comida',
  'visita',
  'otros',
];

List<RowData> splitsOf(RowData row) =>
    (row['expense_splits'] as List).cast<RowData>().toList()
      ..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));

class Expenses extends StatefulWidget {
  const Expenses({super.key, required this.access, required this.rows});
  final TripAccess access;
  final List<RowData> rows;

  @override
  State<Expenses> createState() => _ExpensesState();
}

class _ExpensesState extends State<Expenses> {
  String category = '', payer = '';

  Future<void> edit([RowData? row]) async {
    final access = widget.access;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ExpenseEditor(access: access, row: row),
      ),
    );
    if (saved == true) await access.refresh();
  }

  void detail(RowData row) {
    final access = widget.access;
    final names = access.names;
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => _ExpensePage(
          title: row['title'],
          children: [
            Card(
              child: JournalRow(
                leading: const Icon(Icons.receipt_long_outlined),
                title: Text(money(row['amount_cents']), style: display(28)),
                subtitle: Text(
                  '${dateLabel(row['date'])} · ${row['category']}\nPagó ${names[row['paid_by']]}',
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text('Reparto', style: display(24)),
            for (final part in splitsOf(row))
              JournalRow(
                title: Text(names[part['user_id']]!),
                trailing: Text(
                  money(part['amount_cents']),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void summary() {
    final names = widget.access.names;
    final items = widget.rows.map<ExpenseAmount>(
      (row) => (
        payer: row['paid_by'] as String,
        cents: row['amount_cents'] as int,
        shares: splitsOf(row)
            .map<Share>(
              (part) => (
                user: part['user_id'] as String,
                cents: part['amount_cents'] as int,
              ),
            )
            .toList(),
      ),
    );
    final result = balances(names.keys, items);
    final total = result.values.fold(0, (sum, value) => sum + value.paid);
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => _ExpensePage(
          title: 'Balance del viaje',
          children: [
            Container(
              decoration: BoxDecoration(
                color: navy,
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gasto total',
                          style: smallLabel.copyWith(color: butter),
                        ),
                        const SizedBox(height: 7),
                        Text(money(total), style: display(42, color: onDark)),
                      ],
                    ),
                  ),
                  const BrandMark(size: 40),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (final entry in result.entries)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(names[entry.key]!, style: display(23)),
                      const SizedBox(height: 6),
                      Text(
                        'Ha pagado ${money(entry.value.paid)} · Le corresponde ${money(entry.value.assigned)}',
                        style: TextStyle(
                          fontSize: 14,
                          color: context.travelColors.onSurfaceVariant,
                        ),
                      ),
                      const Divider(height: 20),
                      Row(
                        children: [
                          Icon(
                            entry.value.net > 0
                                ? Icons.south_west
                                : entry.value.net < 0
                                ? Icons.north_east
                                : Icons.check,
                            size: 19,
                            color: entry.value.net < 0
                                ? context.travelColors.error
                                : context.travelColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              entry.value.net == 0
                                  ? 'Al día'
                                  : entry.value.net > 0
                                  ? 'Debe recibir'
                                  : 'Debe aportar',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            money(entry.value.net.abs()),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: entry.value.net < 0
                                  ? context.travelColors.error
                                  : context.travelColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final access = widget.access;
    final names = access.names;
    final categories = {
      ...expenseCategories,
      ...widget.rows.map((row) => row['category'] as String),
    };
    final filtered = widget.rows.where(
      (row) =>
          (category.isEmpty || row['category'] == category) &&
          (payer.isEmpty || row['paid_by'] == payer),
    );
    return RefreshIndicator(
      onRefresh: access.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        children: [
          Wrap(
            spacing: 8,
            children: [
              JournalButton.outline(
                onPressed: summary,
                icon: const Icon(Icons.calculate_outlined),
                label: const Text('Ver balance'),
              ),
              if (access.canCreate)
                JournalButton.icon(
                  onPressed: edit,
                  icon: const Icon(Icons.add),
                  label: const Text('Gasto'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          selectField('Categoría', category, {
            '': 'Todas',
            for (final value in categories) value: value,
          }, (v) => setState(() => category = v!)),
          const SizedBox(height: 8),
          selectField('Pagador', payer, {
            '': 'Todos',
            ...names,
          }, (v) => setState(() => payer = v!)),
          const SizedBox(height: 8),
          if (filtered.isEmpty)
            const JournalRow(
              leading: Icon(Icons.receipt_long),
              title: Text('No hay gastos para estos filtros.'),
            ),
          for (final row in filtered)
            Card(
              child: JournalRow(
                leading: const Icon(Icons.receipt_long_outlined),
                title: Text(row['title']),
                subtitle: Text(
                  '${money(row['amount_cents'])} · ${row['category']}\n${dateLabel(row['date'])} · Pagó ${names[row['paid_by']]}',
                ),
                onTap: () => detail(row),
                trailing: access.canEdit(row)
                    ? PopupMenuButton<String>(
                        onSelected: (value) => value == 'edit'
                            ? edit(row)
                            : access.remove(
                                context,
                                'expense',
                                'el gasto',
                                row,
                              ),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Editar')),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Eliminar'),
                          ),
                        ],
                      )
                    : const Icon(Icons.chevron_right),
              ),
            ),
        ],
      ),
    );
  }
}

class ExpenseEditor extends StatefulWidget {
  const ExpenseEditor({super.key, required this.access, this.row});
  final TripAccess access;
  final RowData? row;

  @override
  State<ExpenseEditor> createState() => _ExpenseEditorState();
}

class _ExpenseEditorState extends State<ExpenseEditor> {
  late String title, amount, category, payer;
  late DateTime date;
  late bool custom;
  final participants = <String>[];
  final values = <String, String>{};
  final form = GlobalKey<FormState>();
  bool busy = false;
  Object? failure;

  String inputAmount(int cents) =>
      '${cents ~/ 100},${(cents % 100).toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    final row = widget.row;
    title = row?['title'] ?? '';
    amount = row == null ? '' : inputAmount(row['amount_cents']);
    category = row?['category'] ?? expenseCategories.first;
    payer = row?['paid_by'] ?? widget.access.backend.user;
    date = row == null
        ? DateUtils.dateOnly(DateTime.now())
        : DateTime.parse(row['date']);
    custom = row != null;
    if (row != null) {
      for (final part in splitsOf(row)) {
        final id = part['user_id'] as String;
        participants.add(id);
        values[id] = inputAmount(part['amount_cents']);
      }
    }
  }

  List<int> get preview {
    final total = parseCents(amount);
    if (custom) {
      return [
        for (final id in participants) parseCents(values[id] ?? '') ?? -1,
      ];
    }
    return total == null || total <= 0 || participants.isEmpty
        ? []
        : equalShares(total, participants.length);
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    form.currentState!.save();
    final total = parseCents(amount)!;
    final shares = preview;
    if (!validShares(total, shares)) return;
    setState(() {
      busy = true;
      failure = null;
    });
    try {
      await widget.access.rpc('save_expense', {
        'p_id': widget.row?['id'],
        'p_title': title,
        'p_amount': total,
        'p_date': dateKey(date),
        'p_category': category,
        'p_paid_by': payer,
        'p_splits': [
          for (var index = 0; index < participants.length; index++)
            {'user_id': participants[index], 'amount_cents': shares[index]},
        ],
      });
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => failure = error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final names = widget.access.names;
    final shares = preview;
    final categories = {...expenseCategories, category};
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: const Masthead(back: true),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Form(
              key: form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    widget.row == null ? 'Nuevo gasto' : 'Editar gasto',
                    style: display(34),
                  ),
                  const SizedBox(height: 24),
                  IgnorePointer(
                    ignoring: busy,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        textField(
                          'Concepto',
                          title,
                          (v) => title = v,
                          validator: requiredText,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          initialValue: amount,
                          decoration: field('Importe en euros'),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (v) => setState(() => amount = v),
                          validator: (v) => (parseCents(v ?? '') ?? 0) <= 0
                              ? 'Introduce un importe positivo con hasta dos decimales'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        DateField(
                          label: 'Fecha del gasto',
                          initial: date,
                          save: (v) => date = v,
                        ),
                        const SizedBox(height: 12),
                        selectField('Categoría', category, {
                          for (final value in categories) value: value,
                        }, (v) => category = v!),
                        const SizedBox(height: 12),
                        selectField(
                          'Quién pagó',
                          payer,
                          names,
                          (v) => payer = v!,
                        ),
                        ChoiceTile(
                          title: const Text('Reparto personalizado'),
                          subtitle: Text(
                            custom
                                ? 'Introduce la parte de cada persona'
                                : 'Se reparte a partes iguales',
                          ),
                          value: custom,
                          onChanged: (v) => setState(() => custom = v),
                        ),
                        Text(
                          'Participantes',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        for (final member in names.entries)
                          ChoiceTile(
                            title: Text(member.value),
                            value: participants.contains(member.key),
                            onChanged: (v) => setState(() {
                              if (v == true) {
                                participants.add(member.key);
                              } else {
                                participants.remove(member.key);
                              }
                            }),
                          ),
                        for (
                          var index = 0;
                          index < participants.length;
                          index++
                        )
                          if (custom)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: TextFormField(
                                key: ValueKey(participants[index]),
                                initialValue: values[participants[index]],
                                decoration: field(
                                  'Importe de ${names[participants[index]]}',
                                ),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                onChanged: (value) => setState(
                                  () => values[participants[index]] = value,
                                ),
                                validator: (value) =>
                                    parseCents(value ?? '') == null
                                    ? 'Introduce un importe válido'
                                    : null,
                              ),
                            )
                          else if (shares.isNotEmpty)
                            JournalRow(
                              dense: true,
                              title: Text(names[participants[index]]!),
                              trailing: Text(money(shares[index])),
                            ),
                        FormField<void>(
                          validator: (_) {
                            if (participants.isEmpty) {
                              return 'Selecciona al menos un participante';
                            }
                            final total = parseCents(amount);
                            if (custom &&
                                total != null &&
                                !validShares(total, preview)) {
                              return 'El reparto debe sumar exactamente el total';
                            }
                            return null;
                          },
                          builder: (state) => state.errorText == null
                              ? const SizedBox.shrink()
                              : Text(
                                  state.errorText!,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                  if (failure != null)
                    Text(
                      errorText(failure!),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (busy) const LinearProgressIndicator(),
                  const SizedBox(height: 12),
                  if (failure != null && expiredSession(failure!))
                    const ReidentifyButton()
                  else
                    JournalButton(
                      onPressed: busy ? null : submit,
                      child: Text(failure == null ? 'Guardar' : 'Reintentar'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ExpensePage extends StatelessWidget {
  const _ExpensePage({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const Masthead(back: true),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(title, style: display(36)),
              const SizedBox(height: 20),
              ...children,
            ],
          ),
        ),
      ),
    ),
  );
}
