import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:material_ui/material_ui.dart';

class GlassSample {
  const GlassSample(this.image, this.bounds);

  final ui.Image image;
  final Rect bounds;
}

Future<GlassSample?> captureGlass(GlobalKey key) async {
  final boundary = key.currentContext?.findRenderObject();
  if (boundary is! RenderRepaintBoundary ||
      !boundary.attached ||
      !boundary.hasSize ||
      boundary.size.isEmpty) {
    return null;
  }
  final bounds = boundary.localToGlobal(Offset.zero) & boundary.size;
  try {
    return GlassSample(await boundary.toImage(pixelRatio: .65), bounds);
  } catch (_) {
    return null;
  }
}

class GlassSurface extends StatefulWidget {
  const GlassSurface({
    super.key,
    required this.child,
    required this.tint,
    required this.radius,
    this.sample,
    this.align,
  });

  final Widget child;
  final Color tint;
  final double radius;
  final GlassSample? sample;

  /// Maps the lens position to the sampled scene, in logical screen pixels.
  final Offset Function(Rect lens, Rect scene)? align;

  @override
  State<GlassSurface> createState() => _GlassSurfaceState();
}

class _GlassSurfaceState extends State<GlassSurface> {
  static Future<ui.FragmentProgram>? _program;
  ui.FragmentShader? _shader;
  ui.Image? _image;
  bool _loading = false;

  void _updateSample() {
    final old = _image;
    _image = widget.sample?.image.clone();
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    if (_image != null && _shader == null && !_loading) _loadShader();
  }

  Future<void> _loadShader() async {
    _loading = true;
    try {
      final program = await (_program ??= ui.FragmentProgram.fromAsset(
        'shaders/trip_glass.frag',
      ));
      if (mounted) setState(() => _shader = program.fragmentShader());
    } catch (_) {
      // The glass stays readable when the renderer cannot load the shader.
    }
  }

  @override
  void initState() {
    super.initState();
    _updateSample();
  }

  @override
  void didUpdateWidget(GlassSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.sample != oldWidget.sample) _updateSample();
  }

  @override
  void dispose() {
    _shader?.dispose();
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.radius);
    final framed = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: const Color(0x64ffffff)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x32ffffff), Color(0x00ffffff), Color(0x0affffff)],
          stops: [0, .48, 1],
        ),
      ),
      child: widget.child,
    );
    final shader = _shader;
    final image = _image;
    final sample = widget.sample;
    return ClipRRect(
      borderRadius: radius,
      child: shader != null && image != null && sample != null
          ? CustomPaint(
              painter: _GlassPainter(
                shader,
                image,
                sample.bounds,
                widget.tint,
                widget.radius,
                lensOrigin: () {
                  final box = context.findRenderObject() as RenderBox;
                  final lens = box.localToGlobal(Offset.zero) & box.size;
                  return widget.align?.call(lens, sample.bounds) ??
                      lens.topLeft;
                },
              ),
              child: framed,
            )
          : BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: ColoredBox(color: widget.tint, child: framed),
            ),
    );
  }
}

class _GlassPainter extends CustomPainter {
  const _GlassPainter(
    this.shader,
    this.image,
    this.bounds,
    this.tint,
    this.radius, {
    required this.lensOrigin,
  });

  final ui.FragmentShader shader;
  final ui.Image image;
  final Rect bounds;
  final Color tint;
  final double radius;
  final Offset Function() lensOrigin;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final origin = lensOrigin() - bounds.topLeft;
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, bounds.width)
      ..setFloat(3, bounds.height)
      ..setFloat(4, origin.dx)
      ..setFloat(5, origin.dy)
      ..setFloat(6, tint.r)
      ..setFloat(7, tint.g)
      ..setFloat(8, tint.b)
      ..setFloat(9, tint.a)
      ..setFloat(10, radius)
      ..setImageSampler(0, image);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_GlassPainter oldDelegate) => true;
}
