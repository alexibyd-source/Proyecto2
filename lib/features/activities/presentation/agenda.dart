import 'package:material_ui/material_ui.dart';

import '../../../core/services/backend.dart';
import '../../../core/widgets/common.dart';
import '../../trips/presentation/trip_screen.dart';

class Agenda extends StatefulWidget {
  const Agenda({super.key, required this.access, required this.rows});
  final TripAccess access;
  final List<RowData> rows;

  @override
  State<Agenda> createState() => _AgendaState();
}

class _AgendaState extends State<Agenda> {
  String? category;
  DateTime? day;

  Future<void> edit(DateTime selected, [RowData? row]) async {
    final access = widget.access;
    final first = DateTime.parse(access.trip['start_date']);
    final last = DateTime.parse(access.trip['end_date']);
    var title = row?['title'] as String? ?? '';
    var date = row == null ? selected : DateTime.parse(row['date']);
    var start = row == null
        ? const TimeOfDay(hour: 9, minute: 0)
        : parseTime(row['start_time']);
    var end = row?['end_time'] == null ? null : parseTime(row!['end_time']);
    var type = row?['category'] as String? ?? activityCategories.first;
    var address = row?['address'] as String? ?? '';
    var notes = row?['notes'] as String? ?? '';
    if (await openForm(
          context,
          row == null ? 'Nueva actividad' : 'Editar actividad',
          [
            textField(
              'Título',
              title,
              (v) => title = v,
              validator: requiredText,
            ),
            DateField(
              label: 'Día en el destino',
              initial: date,
              save: (v) => date = v,
              first: first,
              last: last,
            ),
            TimeField(
              label: 'Hora de inicio',
              initial: start,
              save: (v) => start = v!,
            ),
            TimeField(
              label: 'Hora de fin',
              initial: end,
              optional: true,
              save: (v) => end = v,
              validate: (v) =>
                  v != null && timeKey(v).compareTo(timeKey(start)) <= 0
                  ? 'Debe ser posterior al inicio'
                  : null,
            ),
            selectField('Categoría', type, {
              for (final value in activityCategories) value: value,
            }, (v) => type = v!),
            textField('Dirección', address, (v) => address = v),
            textField('Notas', notes, (v) => notes = v, lines: 3),
          ],
          () async {
            await access.rpc('save_activity', {
              'p_id': row?['id'],
              'p_title': title,
              'p_date': dateKey(date),
              'p_start': timeKey(start),
              'p_end': end == null ? null : timeKey(end!),
              'p_category': type,
              'p_address': address.trim(),
              'p_notes': notes.trim(),
            });
          },
        ) ||
        mounted) {
      await access.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final access = widget.access;
    final first = DateTime.parse(access.trip['start_date']);
    final last = DateTime.parse(access.trip['end_date']);
    final selected = day == null || day!.isBefore(first) || day!.isAfter(last)
        ? first
        : day!;
    final groups = <String, List<RowData>>{};
    for (final row in widget.rows) {
      if ((day == null || row['date'] == dateKey(selected)) &&
          (category == null || row['category'] == category)) {
        groups.putIfAbsent(row['date'], () => []).add(row);
      }
    }
    return RefreshIndicator(
      onRefresh: access.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              JournalButton.outline(
                icon: const Icon(Icons.calendar_today),
                label: Text(
                  day == null ? 'Todos los días' : dateLabel(dateKey(selected)),
                ),
                onPressed: () async {
                  final date = await showDatePicker(
                    context: context,
                    firstDate: first,
                    lastDate: last,
                    initialDate: selected,
                  );
                  if (date != null && mounted) setState(() => day = date);
                },
              ),
              if (day != null)
                JournalButton.link(
                  onPressed: () => setState(() => day = null),
                  child: const Text('Ver todos'),
                ),
              if (access.canCreate)
                JournalButton.icon(
                  onPressed: () => edit(selected),
                  icon: const Icon(Icons.add),
                  label: const Text('Actividad'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          selectField('Categoría', category ?? '', {
            '': 'Todas',
            for (final value in activityCategories) value: value,
          }, (value) => setState(() => category = value == '' ? null : value)),
          const SizedBox(height: 12),
          if (groups.isEmpty)
            JournalRow(
              leading: const Icon(Icons.event_busy),
              title: Text(
                day == null
                    ? 'No hay actividades en los días del viaje.'
                    : 'No hay actividades el ${dateLabel(dateKey(selected))}.',
              ),
            ),
          for (final group in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                dateLabel(group.key),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final row in group.value)
              Card(
                child: JournalRow(
                  leading: Icon(switch (row['category']) {
                    'comida' => Icons.restaurant_outlined,
                    'alojamiento' => Icons.bed_outlined,
                    'transporte' => Icons.tram_outlined,
                    'tiempo libre' => Icons.park_outlined,
                    _ => Icons.explore_outlined,
                  }),
                  title: Text(row['title']),
                  subtitle: Text(
                    [
                      '${(row['start_time'] as String).substring(0, 5)}'
                          '${row['end_time'] == null ? '' : ' – ${(row['end_time'] as String).substring(0, 5)}'} · ${row['category']}',
                      if ((row['address'] as String?)?.isNotEmpty == true)
                        row['address'] as String,
                      if ((row['notes'] as String?)?.isNotEmpty == true)
                        row['notes'] as String,
                    ].join('\n'),
                  ),
                  trailing: access.canEdit(row)
                      ? TravelPopupMenuButton<String>(
                          onSelected: (value) => value == 'edit'
                              ? edit(selected, row)
                              : access.remove(
                                  context,
                                  'activity',
                                  'la actividad',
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
                      : null,
                ),
              ),
          ],
        ],
      ),
    );
  }
}
