import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/journal.dart';

class TripGlass extends StatefulWidget {
  const TripGlass({super.key, required this.child, required this.radius});

  final Widget child;
  final BorderRadius radius;

  @override
  State<TripGlass> createState() => _TripGlassState();
}

class _TripGlassState extends State<TripGlass> {
  ui.FragmentShader? _shader;
  ui.Image? _scene;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final program = await ui.FragmentProgram.fromAsset(
        'shaders/trip_glass.frag',
      );
      if (!mounted) return;
      final bytes = await rootBundle.load(poster);
      if (!mounted) return;
      final codec = await ui.instantiateImageCodec(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        targetWidth: 640,
        allowUpscaling: false,
      );
      try {
        final frame = await codec.getNextFrame();
        if (!mounted) {
          frame.image.dispose();
          return;
        }
        try {
          final shader = program.fragmentShader();
          setState(() {
            _shader = shader;
            _scene = frame.image;
          });
        } catch (_) {
          frame.image.dispose();
          rethrow;
        }
      } finally {
        codec.dispose();
      }
    } catch (_) {
      // The navigation keeps its translucent surface if shaders are unavailable.
    }
  }

  @override
  void dispose() {
    _shader?.dispose();
    _scene?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;
    final scene = _scene;
    final framed = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: widget.radius,
        border: Border.all(color: const Color(0x66ffffff)),
      ),
      child: widget.child,
    );
    if (shader != null && scene != null) {
      return CustomPaint(
        painter: _RefractionPainter(shader, scene),
        child: framed,
      );
    }
    return BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
      child: ColoredBox(color: const Color(0xec122f38), child: framed),
    );
  }
}

class _RefractionPainter extends CustomPainter {
  const _RefractionPainter(this.shader, this.scene);

  final ui.FragmentShader shader;
  final ui.Image scene;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, scene.width.toDouble())
      ..setFloat(3, scene.height.toDouble())
      ..setImageSampler(0, scene);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_RefractionPainter oldDelegate) =>
      shader != oldDelegate.shader || scene != oldDelegate.scene;
}
