import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'travel_glass.dart';

class TravelAppearance extends StatefulWidget {
  const TravelAppearance({super.key, required this.builder});

  final Widget Function(ThemeMode mode) builder;

  @override
  State<TravelAppearance> createState() => _TravelAppearanceState();
}

class _TravelAppearanceState extends State<TravelAppearance> {
  static const _preferenceKey = 'viajetogether.theme';

  late final Future<SharedPreferences?> _preferences;
  Future<void> _pendingWrite = Future<void>.value();
  ThemeMode _mode = ThemeMode.system;
  bool _selected = false;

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
    if (!mounted || _selected) return;
    final stored = preferences?.get(_preferenceKey);
    final mode = switch (stored) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    if (mode != _mode) setState(() => _mode = mode);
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

  @override
  Widget build(BuildContext context) => _AppearanceScope(
    mode: _mode,
    onSelect: _select,
    child: widget.builder(_mode),
  );
}

class _AppearanceScope extends InheritedWidget {
  const _AppearanceScope({
    required this.mode,
    required this.onSelect,
    required super.child,
  });

  final ThemeMode mode;
  final ValueChanged<ThemeMode> onSelect;

  @override
  bool updateShouldNotify(_AppearanceScope oldWidget) => mode != oldWidget.mode;
}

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
    return TravelPopupMenuButton<ThemeMode>(
      tooltip: 'Tema de la aplicación',
      initialValue: appearance.mode,
      icon: Icon(_options[appearance.mode]!.icon),
      onSelected: appearance.onSelect,
      itemBuilder: (_) => [
        for (final option in _options.entries)
          CheckedPopupMenuItem(
            value: option.key,
            checked: option.key == appearance.mode,
            child: Text(option.value.label),
          ),
      ],
    );
  }
}
