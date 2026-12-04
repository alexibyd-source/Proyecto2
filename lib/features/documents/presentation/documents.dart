import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/backend.dart';
import '../../../core/widgets/common.dart';
import '../../trips/presentation/trip_screen.dart';

const documentTypes = {
  'pdf': 'application/pdf',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
};
const maxBytes = 10 * 1024 * 1024;

class Documents extends StatefulWidget {
  const Documents({super.key, required this.access, required this.rows});
  final TripAccess access;
  final List<RowData> rows;

  @override
  State<Documents> createState() => _DocumentsState();
}

class _DocumentsState extends State<Documents> {
  bool picking = false;
  String? opening;

  Future<void> upload() async {
    if (picking) return;
    final access = widget.access;
    setState(() => picking = true);
    final progress = ValueNotifier<double?>(null);
    try {
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        withData: kIsWeb,
        allowedExtensions: documentTypes.keys.toList(),
      );
      if (!mounted || selection == null) return;
      final file = selection.files.single;
      final extension = file.extension?.toLowerCase();
      final mime = documentTypes[extension];
      if (mime == null ||
          file.size > maxBytes ||
          file.size <= 0 ||
          (kIsWeb ? file.bytes == null : file.path == null)) {
        showMessage(context, 'Elige un PDF, JPEG o PNG de hasta 10 MB.');
        return;
      }
      var title = file.name;
      final path = access.backend.documentPath(access.id, extension!);
      var attempted = false;
      final saved = await openForm(
        context,
        'Subir documento',
        [
          Text(file.name),
          textField(
            'Título visible',
            title,
            (v) => title = v,
            validator: requiredText,
          ),
        ],
        () async {
          progress.value = null;
          final metadata = {'p_title': title, 'p_path': path};
          if (attempted) {
            try {
              await access.rpc('register_document', metadata);
              progress.value = 1;
              return;
            } on PostgrestException catch (error) {
              if (error.code != 'P0002') rethrow;
            }
          }
          final bytes = file.bytes ?? await file.xFile.readAsBytes();
          if (bytes.isEmpty || bytes.length > maxBytes) {
            throw const StorageException(
              'El archivo supera el tamaño permitido o está vacío.',
            );
          }
          attempted = true;
          await access.backend.upload(
            path,
            bytes,
            mime,
            (value) => progress.value = value,
          );
          await access.rpc('register_document', metadata);
          progress.value = 1;
        },
        progress: progress,
      );
      if (!saved && attempted) {
        try {
          await access.backend.removeFile(path);
        } catch (_) {
          /* The orphan can be removed when the connection returns. */
        }
      }
      await access.refresh();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      progress.dispose();
      if (mounted) setState(() => picking = false);
    }
  }

  Future<void> cleanOrphans() async {
    final access = widget.access;
    if (access.backend.preview) {
      await access.refresh();
      return;
    }
    try {
      final paths = (await access.rpc('abandoned_documents', {})) as List;
      if (paths.isNotEmpty) {
        await access.backend.client.storage
            .from(documentBucket)
            .remove(paths.cast<String>());
      }
    } catch (_) {
      /* A later refresh can retry cleanup. */
    }
    await access.refresh();
  }

  Future<void> open(RowData row, {bool download = false}) async {
    if (widget.access.backend.preview) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(row['title']),
          content: SizedBox(
            width: 480,
            child: Image.asset(
              row['asset_path'] as String,
              fit: BoxFit.contain,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
      return;
    }
    if (opening != null) return;
    setState(() => opening = row['id']);
    try {
      final url = await widget.access.backend.client.storage
          .from(documentBucket)
          .createSignedUrl(
            row['storage_path'],
            60,
            download: download ? DownloadBehavior.withOriginalName : null,
          );
      if (!await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        throw const StorageException(
          'No se encontró una aplicación para abrir el archivo.',
        );
      }
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => opening = null);
    }
  }

  Future<void> rename(RowData row) async {
    final access = widget.access;
    var title = row['title'] as String;
    if (await openForm(
      context,
      'Editar título',
      [
        textField(
          'Título visible',
          title,
          (v) => title = v,
          validator: requiredText,
        ),
      ],
      () async {
        await access.rpc('rename_document', {
          'p_id': row['id'],
          'p_title': title,
        });
      },
    )) {
      await access.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final access = widget.access;
    return RefreshIndicator(
      onRefresh: cleanOrphans,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        children: [
          if (access.canCreate)
            Align(
              alignment: Alignment.centerLeft,
              child: JournalButton.icon(
                onPressed: picking ? null : upload,
                icon: const Icon(Icons.upload_file),
                label: const Text('Subir documento'),
              ),
            ),
          if (widget.rows.isEmpty)
            const JournalRow(
              leading: Icon(Icons.folder_open),
              title: Text('Todavía no hay documentos.'),
            ),
          for (final row in widget.rows)
            Card(
              child: JournalRow(
                leading: Icon(
                  row['mime_type'] == 'application/pdf'
                      ? Icons.picture_as_pdf_outlined
                      : Icons.image_outlined,
                ),
                title: Text(row['title']),
                subtitle: Text(
                  '${access.names[row['created_by']]} · ${dateLabel(row['created_at'])}',
                ),
                onTap: () => open(row),
                trailing: opening == row['id']
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : TravelPopupMenuButton<String>(
                        onSelected: (value) => switch (value) {
                          'open' => open(row),
                          'download' => open(row, download: true),
                          'rename' => rename(row),
                          _ => access.remove(
                            context,
                            'document',
                            'el documento',
                            row,
                          ),
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'open',
                            child: Text('Abrir'),
                          ),
                          if (!access.backend.preview)
                            const PopupMenuItem(
                              value: 'download',
                              child: Text('Descargar'),
                            ),
                          if (access.canEdit(row)) ...const [
                            PopupMenuItem(
                              value: 'rename',
                              child: Text('Editar título'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Eliminar'),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
        ],
      ),
    );
  }
}
