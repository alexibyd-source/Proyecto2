import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../../../core/services/backend.dart';
import '../../../core/widgets/common.dart';

const _coverTypes = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
};
const _maxCoverBytes = 5 * 1024 * 1024;
typedef CoverSelection = ({Uint8List bytes, String extension, String mime});

class TripCoverField extends StatefulWidget {
  const TripCoverField({super.key, required this.onChanged, this.currentCover});

  final ValueChanged<CoverSelection?> onChanged;
  final Widget? currentCover;

  @override
  State<TripCoverField> createState() => _TripCoverFieldState();
}

class _TripCoverFieldState extends State<TripCoverField> {
  CoverSelection? selection;
  bool removed = false;
  bool picking = false;

  void select(CoverSelection? value) {
    setState(() {
      selection = value;
      removed = value == null;
    });
    widget.onChanged(value);
  }

  Future<void> pick() async {
    setState(() => picking = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: _coverTypes.keys.toList(),
        withData: kIsWeb,
      );
      if (!mounted || result == null) return;

      final file = result.files.single;
      final extension = file.extension?.toLowerCase();
      final mime = _coverTypes[extension];
      if (extension == null ||
          mime == null ||
          file.size <= 0 ||
          file.size > _maxCoverBytes ||
          (kIsWeb ? file.bytes == null : file.path == null)) {
        showMessage(context, 'Elige una imagen JPG, PNG o WebP de hasta 5 MB.');
        return;
      }

      final bytes = file.bytes ?? await file.xFile.readAsBytes();
      if (bytes.isEmpty || bytes.length > _maxCoverBytes) {
        if (mounted) {
          showMessage(
            context,
            'Elige una imagen JPG, PNG o WebP de hasta 5 MB.',
          );
        }
        return;
      }

      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 320);
      try {
        final frame = await codec.getNextFrame();
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
      if (mounted) select((bytes: bytes, extension: extension, mime: mime));
    } catch (_) {
      if (mounted) showMessage(context, 'No se pudo abrir la imagen.');
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cover = selection;
    Widget? preview = removed ? null : widget.currentCover;
    if (cover != null) {
      preview = Image.memory(
        cover.bytes,
        cacheWidth: 640,
        fit: BoxFit.cover,
        semanticLabel: 'Vista previa de la portada',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (preview != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: 140,
              width: double.infinity,
              child: preview,
            ),
          ),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: picking ? null : pick,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(preview == null ? 'Añadir portada' : 'Cambiar portada'),
            ),
            if (preview != null)
              TextButton(
                onPressed: picking ? null : () => select(null),
                child: const Text('Quitar portada'),
              ),
          ],
        ),
        const Text('Opcional · JPG, PNG o WebP · Hasta 5 MB'),
      ],
    );
  }
}

class TripCoverImage extends StatefulWidget {
  const TripCoverImage({
    super.key,
    required this.backend,
    required this.path,
    this.fallback = const SizedBox.shrink(),
  });

  final Backend backend;
  final String path;
  final Widget fallback;

  @override
  State<TripCoverImage> createState() => _TripCoverImageState();
}

class _TripCoverImageState extends State<TripCoverImage> {
  late Future<String> url = widget.backend.tripCoverUrl(widget.path);

  @override
  void didUpdateWidget(TripCoverImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.path != oldWidget.path || widget.backend != oldWidget.backend) {
      url = widget.backend.tripCoverUrl(widget.path);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: url,
    builder: (context, snapshot) {
      final source = snapshot.data;
      if (snapshot.connectionState != ConnectionState.done || source == null) {
        return widget.fallback;
      }
      return Image.network(
        source,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => widget.fallback,
      );
    },
  );
}
