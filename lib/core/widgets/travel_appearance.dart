import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'glass_surface.dart';

class TravelAppearance extends StatefulWidget {
  const TravelAppearance({super.key, required this.builder});

  final Widget Function(ThemeMode mode) builder;

  @override
  State<TravelAppearance> createState() => _TravelAppearanceState();
}

class _TravelAppearanceState extends State<TravelAppearance> {
  static const _preferenceKey = 'viajetogether.theme';
  static const _glassPreferenceKey = 'viajetogether.iosGlass';

  late final Future<SharedPreferences?> _preferences;
  Future<void> _pendingWrite = Future<void>.value();
  ThemeMode _mode = ThemeMode.system;
  bool _selected = false;
  bool _iosGlass = true;
  bool _glassSelected = false;
  final _scene = GlobalKey();

  @override
  void initState() {
    super.initState();
    _preferences = _openPreferences();
    unawaited(_restore());
  }

  Future<SharedPreferences?> _openPreferences() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  Future<void> _restore() async {
    final preferences = await _preferences;
    if (!mounted) return;
    final stored = preferences?.get(_preferenceKey);
    final mode = switch (stored) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    final glass = preferences?.get(_glassPreferenceKey) != false;
    setState(() {
      if (!_selected) _mode = mode;
      if (!_glassSelected) _iosGlass = glass;
    });
  }

  void _select(ThemeMode mode) {
    _selected = true;
    if (mode != _mode) setState(() => _mode = mode);
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        await (await _preferences)?.setString(_preferenceKey, mode.name);
      } catch (_) {
        // The selected theme still applies for this session.
      }
    });
  }

  void _toggleGlass() {
    _glassSelected = true;
    setState(() => _iosGlass = !_iosGlass);
    final enabled = _iosGlass;
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        await (await _preferences)?.setBool(_glassPreferenceKey, enabled);
      } catch (_) {
        // The selected appearance still applies for this session.
      }
    });
  }

  @override
  Widget build(BuildContext context) => _AppearanceScope(
    mode: _mode,
    onSelect: _select,
    iosGlass: _iosGlass,
    onToggleGlass: _toggleGlass,
    scene: _scene,
    child: _isIOS
        ? RepaintBoundary(key: _scene, child: widget.builder(_mode))
        : widget.builder(_mode),
  );
}

class _AppearanceScope extends InheritedWidget {
  const _AppearanceScope({
    required this.mode,
    required this.onSelect,
    required this.iosGlass,
    required this.onToggleGlass,
    required this.scene,
    required super.child,
  });

  final ThemeMode mode;
  final ValueChanged<ThemeMode> onSelect;
  final bool iosGlass;
  final VoidCallback onToggleGlass;
  final GlobalKey scene;

  @override
  bool updateShouldNotify(_AppearanceScope oldWidget) =>
      mode != oldWidget.mode || iosGlass != oldWidget.iosGlass;
}

bool get _isIOS => defaultTargetPlatform == TargetPlatform.iOS;

bool useIOSGlass(BuildContext context) =>
    _isIOS &&
    !MediaQuery.highContrastOf(context) &&
    (context.dependOnInheritedWidgetOfExactType<_AppearanceScope>()?.iosGlass ??
        false);

class TravelThemeMenu extends StatelessWidget {
  const TravelThemeMenu({super.key});

  static const _options = {
    ThemeMode.light: (label: 'Claro', icon: Icons.light_mode_outlined),
    ThemeMode.dark: (label: 'Oscuro', icon: Icons.dark_mode_outlined),
    ThemeMode.system: (
      label: 'Del dispositivo',
      icon: Icons.brightness_auto_outlined,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final appearance = context
        .dependOnInheritedWidgetOfExactType<_AppearanceScope>();
    if (appearance == null) return const SizedBox.shrink();
    return GlassMenuButton<Object>(
      tooltip: 'Tema de la aplicación',
      initialValue: appearance.mode,
      icon: Icon(_options[appearance.mode]!.icon),
      onSelected: (option) {
        if (option is ThemeMode) {
          appearance.onSelect(option);
        } else {
          appearance.onToggleGlass();
        }
      },
      itemBuilder: (_) => [
        for (final option in _options.entries)
          CheckedPopupMenuItem(
            value: option.key,
            checked: option.key == appearance.mode,
            child: Text(option.value.label),
          ),
        if (_isIOS) ...[
          const PopupMenuDivider(),
          CheckedPopupMenuItem(
            value: _glassOption,
            checked: appearance.iosGlass,
            child: const Text('Efecto cristal en el viaje'),
          ),
        ],
      ],
    );
  }

  static const _glassOption = 'iosGlass';
}

class GlassMenuButton<T> extends PopupMenuButton<T> {
  const GlassMenuButton({
    super.key,
    required super.itemBuilder,
    super.initialValue,
    super.onSelected,
    super.tooltip,
    super.enabled,
    super.icon,
    super.position,
    super.style,
  });

  @override
  PopupMenuButtonState<T> createState() => _GlassMenuButtonState<T>();
}

class _GlassMenuButtonState<T> extends PopupMenuButtonState<T> {
  bool _open = false;

  @override
  void showButtonMenu() {
    if (!useIOSGlass(context)) {
      super.showButtonMenu();
      return;
    }
    if (!_open) unawaited(_showGlassMenu());
  }

  Future<void> _showGlassMenu() async {
    final items = widget.itemBuilder(context);
    if (items.isEmpty) return;
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final button = context.findRenderObject()! as RenderBox;
    final anchor = Rect.fromPoints(
      button.localToGlobal(
        Offset(0, button.size.height + 5),
        ancestor: overlay,
      ),
      button.localToGlobal(
        Offset(button.size.width, button.size.height + 5),
        ancestor: overlay,
      ),
    );
    final tint = Theme.of(context).colorScheme.surface.withValues(alpha: .82);
    final scene = context
        .getInheritedWidgetOfExactType<_AppearanceScope>()!
        .scene;
    // Sample before the menu enters the overlay, so it cannot refract itself.
    final sample = captureGlass(scene);
    _open = true;
    try {
      final selected = await showMenu<T>(
        context: context,
        position: RelativeRect.fromRect(anchor, Offset.zero & overlay.size),
        color: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        menuPadding: EdgeInsets.zero,
        elevation: 10,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        items: [_GlassMenuEntry(items: items, sample: sample, tint: tint)],
      );
      if (mounted && selected != null) widget.onSelected?.call(selected);
    } finally {
      _open = false;
      unawaited(sample.then((value) => value?.image.dispose()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final button = super.build(context);
    if (!useIOSGlass(context)) return button;
    return GlassSurface(
      tint: Theme.of(context).colorScheme.surface.withValues(alpha: .55),
      radius: 22,
      child: button,
    );
  }
}

class _GlassMenuEntry<T> extends PopupMenuEntry<T> {
  const _GlassMenuEntry({
    required this.items,
    required this.sample,
    required this.tint,
  });

  final List<PopupMenuEntry<T>> items;
  final Future<GlassSample?> sample;
  final Color tint;

  @override
  double get height => 0;

  @override
  bool represents(T? value) => false;

  @override
  State<_GlassMenuEntry<T>> createState() => _GlassMenuEntryState<T>();
}

class _GlassMenuEntryState<T> extends State<_GlassMenuEntry<T>> {
  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: widget.sample,
    builder: (context, snapshot) => GlassSurface(
      radius: 22,
      tint: widget.tint,
      sample: snapshot.data,
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: widget.items,
          ),
        ),
      ),
    ),
  );
}
