import 'dart:async';
import 'dart:math' show min;

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/backend.dart';
import '../../../core/widgets/common.dart';
import '../../trips/presentation/trip_screen.dart';
import '../domain/money.dart';
import 'stripe_demo_panel.dart';

typedef _Settlement = ({
  bool archived,
  List<RowData> balances,
  List<RowData> proposals,
  List<RowData> payments,
});

class BalanceScreen extends StatefulWidget {
  const BalanceScreen({
    super.key,
    required this.access,
    required this.previewExpenses,
  });

  final TripAccess access;
  final List<RowData> previewExpenses;

  @override
  State<BalanceScreen> createState() => _BalanceScreenState();
}

class _BalanceScreenState extends State<BalanceScreen>
    with WidgetsBindingObserver {
  TripAccess get access => widget.access;
  late Future<_Settlement> _data = _load();
  RealtimeChannel? _channel;
  bool _resolving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (access.backend.preview) return;
    _channel = access.backend.client
        .channel(
          'settlement:${access.id}',
          opts: const RealtimeChannelConfig(private: true),
        )
        .onBroadcast(
          event: 'settlement_changed',
          callback: (_) => unawaited(_refresh()),
        )
        .subscribe((status, _) {
          if (status == RealtimeSubscribeStatus.subscribed) {
            unawaited(_refresh());
          }
        });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final channel = _channel;
    if (channel != null) {
      unawaited(access.backend.client.removeChannel(channel));
    }
    super.dispose();
  }

  Future<_Settlement> _load() async {
    if (access.backend.preview) return _preview();
    final data =
        await access.rpc('trip_settlement', {}).timeout(panelTimeout)
            as RowData;
    return (
      archived: data['archived'] as bool,
      balances: (data['balances'] as List).cast<RowData>(),
      proposals: (data['proposals'] as List).cast<RowData>(),
      payments: (data['payments'] as List).cast<RowData>(),
    );
  }

  _Settlement _preview() {
    final names = access.names;
    final result = balances(
      names.keys,
      widget.previewExpenses.map(
        (expense) => (
          payer: expense['paid_by'] as String,
          cents: expense['amount_cents'] as int,
          shares: (expense['expense_splits'] as List)
              .cast<RowData>()
              .map(
                (part) => (
                  user: part['user_id'] as String,
                  cents: part['amount_cents'] as int,
                ),
              )
              .toList(),
        ),
      ),
    );
    final ordered = result.keys.toList()..sort();
    final debts = {
      for (final id in ordered)
        if (result[id]!.net < 0) id: -result[id]!.net,
    };
    final credits = {
      for (final id in ordered)
        if (result[id]!.net > 0) id: result[id]!.net,
    };
    final proposals = <RowData>[];
    for (final payer in debts.keys) {
      var debt = debts[payer]!;
      for (final recipient in credits.keys) {
        if (debt == 0) break;
        final amount = min(debt, credits[recipient]!);
        if (amount == 0) continue;
        proposals.add({
          'payer_id': payer,
          'recipient_id': recipient,
          'amount_cents': amount,
        });
        credits[recipient] = credits[recipient]! - amount;
        debt -= amount;
      }
    }
    return (
      archived: access.archived,
      balances: [
        for (final entry in result.entries)
          {
            'member_id': entry.key,
            'name': names[entry.key],
            'paid_cents': entry.value.paid,
            'assigned_cents': entry.value.assigned,
            'pending_cents': entry.value.net,
          },
      ],
      proposals: proposals,
      payments: [],
    );
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final request = _load();
    setState(() => _data = request);
    try {
      await request;
    } catch (_) {
      // AsyncPanel displays the error and retry action.
    }
  }

  Future<void> _register(RowData proposal, String recipient) async {
    final limit = proposal['amount_cents'] as int;
    final initial =
        '${limit ~/ 100},${(limit % 100).toString().padLeft(2, '0')}';
    final requestId = newOperationId();
    var amount = limit;
    final saved = await openForm(
      context,
      'Registrar pago',
      [
        Text('Pago a $recipient. Quedan ${money(limit)} pendientes.'),
        const Text(
          'El saldo se actualizará cuando el destinatario confirme el pago.',
        ),
        textField(
          'Importe pagado (€)',
          initial,
          (value) => amount = parseCents(value, maxCents: limit)!,
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          validator: (value) {
            final cents = parseCents(value ?? '', maxCents: limit);
            return cents == null || cents <= 0
                ? 'Introduce un importe mayor que cero y de hasta ${money(limit)}.'
                : null;
          },
        ),
      ],
      () async {
        await access.rpc('register_trip_payment', {
          'p_recipient': proposal['recipient_id'],
          'p_amount': amount,
          'p_request_id': requestId,
        });
      },
    );
    if (!mounted || !saved) return;
    showMessage(context, 'Pago registrado. Pendiente de confirmación.');
    await _refresh();
  }

  Future<void> _resolve(RowData payment, String action, String label) async {
    if (_resolving) return;
    setState(() => _resolving = true);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(label),
        content: Text(
          action == 'confirm'
              ? 'Confirma que has recibido ${money(payment['amount_cents'])}. Se descontarán del saldo pendiente.'
              : 'El pago de ${money(payment['amount_cents'])} se conservará en el historial.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Volver'),
          ),
          JournalButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(label),
          ),
        ],
      ),
    );
    if (!mounted) return;
    try {
      if (confirmed != true) return;
      await access.rpc('resolve_trip_payment', {
        'p_payment': payment['id'],
        'p_action': action,
      });
      if (mounted) {
        showMessage(
          context,
          action == 'confirm'
              ? 'Pago confirmado. Saldo actualizado.'
              : 'Historial actualizado.',
        );
      }
    } catch (error) {
      if (mounted) showOperationError(context, error);
    } finally {
      if (mounted) setState(() => _resolving = false);
      if (confirmed == true) await _refresh();
    }
  }

  Widget _balanceCard(RowData row) {
    final pending = row['pending_cents'] as int;
    final colors = context.travelColors;
    return Card(
      child: JournalRow(
        title: Text(row['name'], style: display(22)),
        subtitle: Text(
          'Ha pagado ${money(row['paid_cents'])} en gastos · Le corresponde ${money(row['assigned_cents'])}',
        ),
        trailing: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              pending == 0
                  ? 'Al día'
                  : pending > 0
                  ? 'Debe recibir'
                  : 'Debe aportar',
            ),
            Text(
              money(pending.abs()),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: pending < 0 ? colors.error : colors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _paymentCard(RowData row, Map<Object?, String> names, bool canAct) {
    final recipient = row['recipient_id'] == access.backend.user;
    final payer = row['payer_id'] == access.backend.user;
    final pending = row['status'] == 'pending';
    final status = switch (row['status']) {
      'confirmed' => 'Confirmado',
      'rejected' => 'Rechazado',
      'cancelled' => 'Cancelado',
      _ => 'Pendiente de confirmación',
    };
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JournalRow(
            title: Text(
              '${names[row['payer_id']]} → ${names[row['recipient_id']]}',
            ),
            subtitle: Text(
              '$status · ${dateLabel(row['resolved_at'] ?? row['created_at'])}',
            ),
            trailing: Text(money(row['amount_cents'])),
          ),
          if (pending && canAct && (payer || recipient))
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  JournalButton.link(
                    onPressed: _resolving
                        ? null
                        : () => _resolve(
                            row,
                            recipient ? 'reject' : 'cancel',
                            recipient ? 'Rechazar pago' : 'Cancelar pago',
                          ),
                    child: Text(recipient ? 'Rechazar' : 'Cancelar'),
                  ),
                  if (recipient)
                    JournalButton(
                      onPressed: _resolving
                          ? null
                          : () => _resolve(row, 'confirm', 'Confirmar pago'),
                      child: const Text('Confirmar pago'),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: Masthead(
      back: true,
      actions: [
        JournalIcon(
          icon: const Icon(Icons.refresh),
          tooltip: 'Recargar balance',
          onPressed: _refresh,
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: AsyncPanel(
            future: _data,
            retry: _refresh,
            loadingLabel: 'Cargando balance…',
            errorLabel: 'No se pudo cargar el balance',
            content: (data) {
              final names = {
                for (final row in data.balances)
                  row['member_id']: row['name'] as String,
              };
              final total = data.balances.fold<int>(
                0,
                (sum, row) => sum + (row['paid_cents'] as int),
              );
              final canAct = !access.backend.preview && !data.archived;
              return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text('Balance del viaje', style: display(36)),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: navy,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Gasto total',
                            style: smallLabel.copyWith(color: butter),
                          ),
                          const SizedBox(height: 6),
                          Text(money(total), style: display(42, color: onDark)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final row in data.balances) _balanceCard(row),
                    const SizedBox(height: 20),
                    Text('Quién paga a quién', style: display(27)),
                    if (data.proposals.isEmpty)
                      const JournalRow(
                        title: Text('No quedan deudas pendientes.'),
                      ),
                    for (final row in data.proposals)
                      Card(
                        key: ValueKey((row['payer_id'], row['recipient_id'])),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            JournalRow(
                              title: Text(
                                '${names[row['payer_id']]} → ${names[row['recipient_id']]}',
                              ),
                              trailing: Text(money(row['amount_cents'])),
                            ),
                            if (canAct &&
                                row['payer_id'] == access.backend.user)
                              Align(
                                alignment: Alignment.centerRight,
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    0,
                                    12,
                                    10,
                                  ),
                                  child: JournalButton.icon(
                                    icon: const Icon(Icons.payments_outlined),
                                    label: const Text('Registrar pago'),
                                    onPressed: () => _register(
                                      row,
                                      names[row['recipient_id']]!,
                                    ),
                                  ),
                                ),
                              ),
                            if (stripeDemoEnabled &&
                                canAct &&
                                row['payer_id'] == access.backend.user)
                              StripeDemoPanel(
                                backend: access.backend,
                                tripId: access.id,
                                recipientId: row['recipient_id'] as String,
                                amountCents: row['amount_cents'] as int,
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 20),
                    Text('Historial de pagos', style: display(27)),
                    if (data.payments.isEmpty)
                      const JournalRow(
                        title: Text('Todavía no hay pagos registrados.'),
                      ),
                    for (final row in data.payments)
                      _paymentCard(row, names, canAct),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}
