import 'package:flutter/foundation.dart';
import 'package:glisse_flutter/glisse_flutter.dart';
import 'package:material_ui/material_ui.dart';

bool get useTravelGlass =>
    kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

class TravelPopupMenuButton<T> extends StatelessWidget {
  const TravelPopupMenuButton({
    super.key,
    required this.itemBuilder,
    required this.onSelected,
    this.enabled = true,
    this.icon,
    this.initialValue,
    this.position,
    this.style,
    this.tooltip,
  });

  final PopupMenuItemBuilder<T> itemBuilder;
  final PopupMenuItemSelected<T> onSelected;
  final bool enabled;
  final Widget? icon;
  final T? initialValue;
  final PopupMenuPosition? position;
  final ButtonStyle? style;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final glass = useTravelGlass;
    return PopupMenuButton<T>(
      enabled: enabled,
      icon: icon,
      initialValue: glass ? null : initialValue,
      position: position,
      style: style,
      tooltip: tooltip,
      onSelected: onSelected,
      color: glass ? Colors.transparent : null,
      surfaceTintColor: glass ? Colors.transparent : null,
      elevation: glass ? 0 : null,
      menuPadding: glass ? EdgeInsets.zero : null,
      // The glass samples the live backdrop outside the popup's fade layer.
      popUpAnimationStyle: glass ? AnimationStyle.noAnimation : null,
      itemBuilder: glass ? _glassItems : itemBuilder,
    );
  }

  List<PopupMenuEntry<T>> _glassItems(BuildContext context) {
    final items = itemBuilder(context);
    return items.isEmpty ? items : [_GlassMenuPanel<T>(items: items)];
  }
}

class _GlassMenuPanel<T> extends PopupMenuEntry<T> {
  const _GlassMenuPanel({required this.items});

  final List<PopupMenuEntry<T>> items;

  @override
  double get height => 0;

  @override
  bool represents(T? value) => false;

  @override
  State<_GlassMenuPanel<T>> createState() => _GlassMenuPanelState<T>();
}

class _GlassMenuPanelState<T> extends State<_GlassMenuPanel<T>> {
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Glass(
      borderRadius: 19,
      tint: colors.surface.withValues(alpha: .88),
      blur: 15,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: widget.items,
          ),
        ),
      ),
    );
  }
}
