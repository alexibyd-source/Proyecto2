import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const ink = Color(0xff193b3f);
const pine = Color(0xff204c4c);
const ember = Color(0xffad462e);
const paper = Color(0xfff6f3eb);
const sheet = Color(0xfffffcf5);
const rule = Color(0xffd4d2c4);
const muted = Color(0xff506462);
const butter = Color(0xfff0c969);
const poster = 'assets/images/lisboa.jpg';

TextStyle display(double size, {Color color = ink}) => TextStyle(
  fontFamily: 'DMSerif',
  fontSize: size,
  height: 1.06,
  letterSpacing: -size * .027,
  color: color,
);
const smallLabel = TextStyle(
  fontFamily: 'DMSans',
  fontSize: 11,
  fontWeight: FontWeight.w700,
  letterSpacing: 1.4,
  color: muted,
);

ThemeData travelTheme() {
  final rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
  );
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'DMSans',
    colorScheme: ColorScheme.fromSeed(seedColor: pine).copyWith(
      primary: pine,
      onPrimary: Colors.white,
      secondary: ember,
      surface: sheet,
      onSurface: ink,
      onSurfaceVariant: muted,
      outline: rule,
      surfaceContainerHighest: const Color(0xffeae9db),
    ),
  );
  OutlineInputBorder outline(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: color, width: width),
      );
  return base.copyWith(
    scaffoldBackgroundColor: paper,
    textTheme: base.textTheme
        .apply(bodyColor: ink, displayColor: ink)
        .copyWith(
          headlineLarge: display(44),
          headlineMedium: display(34),
          titleLarge: display(26),
          titleMedium: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
        ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: sheet,
      labelStyle: const TextStyle(
        color: muted,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 17, vertical: 16),
      border: outline(rule),
      enabledBorder: outline(rule),
      focusedBorder: outline(pine, 2),
      errorBorder: outline(ember),
      focusedErrorBorder: outline(ember, 2),
    ),
    appBarTheme: AppBarThemeData(
      backgroundColor: paper,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: display(24),
      centerTitle: false,
    ),
    dividerTheme: const DividerThemeData(color: rule, thickness: 1),
    cardTheme: CardThemeData(
      color: sheet,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 5),
      shape: rounded.copyWith(side: const BorderSide(color: rule)),
      clipBehavior: Clip.antiAlias,
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: pine,
      contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 5),
      titleTextStyle: TextStyle(
        fontFamily: 'DMSans',
        fontSize: 17,
        color: ink,
        fontWeight: FontWeight.w700,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: 'DMSans',
        fontSize: 14,
        color: muted,
        height: 1.48,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: sheet,
      shape: rounded.copyWith(side: const BorderSide(color: rule)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: sheet,
      shape: rounded,
      titleTextStyle: display(28),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: ink,
      actionTextColor: butter,
      behavior: SnackBarBehavior.floating,
      shape: rounded,
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: WidgetStateProperty.all(rule),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: pine,
        shape: rounded,
        textStyle: const TextStyle(
          fontFamily: 'DMSans',
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

enum _ButtonLook { primary, outline, link }

class JournalButton extends StatelessWidget {
  const JournalButton({super.key, required this.child, required this.onPressed})
    : icon = null,
      _look = _ButtonLook.primary;
  const JournalButton.icon({
    super.key,
    required Widget label,
    required this.icon,
    required this.onPressed,
  }) : child = label,
       _look = _ButtonLook.primary;
  const JournalButton.outline({
    super.key,
    required Widget label,
    required this.icon,
    required this.onPressed,
  }) : child = label,
       _look = _ButtonLook.outline;
  const JournalButton.link({
    super.key,
    required this.child,
    required this.onPressed,
  }) : icon = null,
       _look = _ButtonLook.link;

  final Widget child;
  final Widget? icon;
  final VoidCallback? onPressed;
  final _ButtonLook _look;

  @override
  Widget build(BuildContext context) {
    final primary = _look == _ButtonLook.primary;
    final link = _look == _ButtonLook.link;
    final fg = primary ? Colors.white : ink;
    final border = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(9),
      side: _look == _ButtonLook.outline
          ? const BorderSide(color: rule)
          : BorderSide.none,
    );
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: Opacity(
        opacity: onPressed == null ? .5 : 1,
        child: Material(
          color: primary
              ? ember
              : link
              ? Colors.transparent
              : sheet,
          shape: border,
          child: InkWell(
            onTap: onPressed,
            customBorder: border,
            mouseCursor: onPressed == null
                ? SystemMouseCursors.basic
                : SystemMouseCursors.click,
            child: Container(
              constraints: const BoxConstraints(minHeight: 46),
              padding: EdgeInsets.symmetric(
                horizontal: link ? 8 : 18,
                vertical: 10,
              ),
              child: IconTheme.merge(
                data: IconThemeData(size: 18, color: fg),
                child: DefaultTextStyle(
                  style: TextStyle(
                    color: fg,
                    fontSize: 14,
                    fontFamily: 'DMSans',
                    fontWeight: FontWeight.w700,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (icon != null) ...[icon!, const SizedBox(width: 9)],
                      Flexible(child: child),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CompassMark extends StatelessWidget {
  const CompassMark({super.key, this.size = 35, this.color = ember});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _CompassPainter(color),
    ),
  );
}

class _CompassPainter extends CustomPainter {
  const _CompassPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;
    final brush = Paint()..color = color;
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final a = -math.pi / 2 + i * math.pi / 8;
      final length =
          r *
          (i.isOdd
              ? .27
              : i % 4 == 0
              ? 1
              : .64);
      final x = math.cos(a) * length, y = math.sin(a) * length;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, brush);
    canvas.drawCircle(Offset.zero, r * .12, Paint()..color = paper);
  }

  @override
  bool shouldRepaint(_CompassPainter oldDelegate) => oldDelegate.color != color;
}

class Masthead extends StatelessWidget implements PreferredSizeWidget {
  const Masthead({super.key, this.actions = const [], this.back = false});
  final List<Widget> actions;
  final bool back;
  @override
  Size get preferredSize => const Size.fromHeight(68);
  @override
  Widget build(BuildContext context) => Material(
    color: paper,
    child: SafeArea(
      bottom: false,
      child: Container(
        height: 68,
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: rule)),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1220),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  if (back) ...[
                    JournalIcon(
                      tooltip: 'Volver',
                      onPressed: () => Navigator.maybePop(context),
                      icon: const Icon(Icons.arrow_back),
                    ),
                    const SizedBox(width: 7),
                  ],
                  const CompassMark(),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'Viaje en Común',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: display(24),
                    ),
                  ),
                  ...actions,
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class JournalIcon extends StatelessWidget {
  const JournalIcon({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
  });
  final Widget icon;
  final VoidCallback? onPressed;
  final String tooltip;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      label: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: IconTheme.merge(
                data: const IconThemeData(size: 20, color: ink),
                child: icon,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class SignatureTabs extends StatelessWidget {
  const SignatureTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelect,
    this.icons,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;
  final List<IconData>? icons;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = icons != null && constraints.maxWidth < 560;
      return Material(
        color: Colors.transparent,
        child: Row(
          mainAxisSize: icons == null ? MainAxisSize.min : MainAxisSize.max,
          children: [
            for (var index = 0; index < labels.length; index++)
              Flexible(
                fit: icons == null ? FlexFit.loose : FlexFit.tight,
                child: Semantics(
                  button: true,
                  selected: selected == index,
                  child: InkWell(
                    onTap: () => onSelect(index),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? 3 : 14,
                        vertical: compact ? 8 : 12,
                      ),
                      constraints: const BoxConstraints(minHeight: 46),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            width: 3,
                            color: selected == index
                                ? ember
                                : Colors.transparent,
                          ),
                        ),
                      ),
                      child: Flex(
                        direction: compact ? Axis.vertical : Axis.horizontal,
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (icons != null) ...[
                            Icon(
                              icons![index],
                              size: 19,
                              color: selected == index ? ember : muted,
                            ),
                            SizedBox(
                              width: compact ? 0 : 8,
                              height: compact ? 2 : 0,
                            ),
                          ],
                          Flexible(
                            flex: compact ? 0 : 1,
                            child: Text(
                              labels[index],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: compact ? 12 : 14,
                                fontWeight: selected == index
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: selected == index ? ink : muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class JournalRow extends StatelessWidget {
  const JournalRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.dense = false,
  });
  final Widget title;
  final Widget? subtitle, leading, trailing;
  final VoidCallback? onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: dense ? 8 : 15),
      child: Row(
        children: [
          if (leading != null) ...[
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xffe8ecde),
                borderRadius: BorderRadius.circular(12),
              ),
              child: IconTheme.merge(
                data: const IconThemeData(color: pine, size: 22),
                child: leading!,
              ),
            ),
            const SizedBox(width: 13),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                DefaultTextStyle(
                  style: const TextStyle(
                    fontFamily: 'DMSans',
                    fontSize: 16,
                    color: ink,
                    fontWeight: FontWeight.w700,
                  ),
                  child: title,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  DefaultTextStyle(
                    style: const TextStyle(
                      fontFamily: 'DMSans',
                      fontSize: 14,
                      height: 1.45,
                      color: muted,
                    ),
                    child: subtitle!,
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    ),
  );
}

class Postcard extends StatelessWidget {
  const Postcard({super.key, this.height = 360});
  final double height;
  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: sheet,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: rule),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          poster,
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
          alignment: const Alignment(-.2, .05),
          semanticLabel:
              'Ilustración de un tranvía amarillo sobre las colinas de Lisboa',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          child: Row(
            children: [
              const Icon(Icons.place_outlined, size: 19, color: ember),
              const SizedBox(width: 8),
              Expanded(child: Text('Lisboa', style: display(24))),
              const Text('PORTUGAL', style: smallLabel),
            ],
          ),
        ),
      ],
    ),
  );
}

class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final Widget title;
  final Widget? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: value,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: value ? const Color(0xffe8ecdf) : sheet,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: value ? pine : rule),
        ),
        clipBehavior: Clip.antiAlias,
        child: JournalRow(
          dense: true,
          title: title,
          subtitle: subtitle,
          onTap: () => onChanged(!value),
          trailing: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(7),
              color: value ? pine : sheet,
              border: Border.all(color: value ? pine : muted),
            ),
            child: value
                ? const Icon(Icons.check, color: sheet, size: 19)
                : null,
          ),
        ),
      ),
    ),
  );
}
