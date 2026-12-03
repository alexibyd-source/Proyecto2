import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    child: widget.builder(_mode),
  );
}

class _AppearanceScope extends InheritedWidget {
  const _AppearanceScope({
    required this.mode,
    required this.onSelect,
    required this.iosGlass,
    required this.onToggleGlass,
    required super.child,
  });

  final ThemeMode mode;
  final ValueChanged<ThemeMode> onSelect;
  final bool iosGlass;
  final VoidCallback onToggleGlass;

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
    return PopupMenuButton<Object>(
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
