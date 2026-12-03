import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/glass_surface.dart';

class TripGlass extends StatelessWidget {
  const TripGlass({
    super.key,
    required this.child,
    required this.side,
    this.scene,
  });

  final Widget child;
  final bool side;
  final ValueListenable<GlassSample?>? scene;

  Widget _surface(GlassSample? sample) => GlassSurface(
    tint: const Color(0xc720424b),
    radius: 27,
    sample: sample,
    align: (lens, scene) => side
        ? Offset(scene.left, lens.top)
        : Offset(
            lens.left,
            (scene.bottom - lens.height)
                .clamp(scene.top, scene.bottom)
                .toDouble(),
          ),
    child: child,
  );

  @override
  Widget build(BuildContext context) => scene == null
      ? _surface(null)
      : ValueListenableBuilder(
          valueListenable: scene!,
          builder: (_, sample, _) => _surface(sample),
        );
}
