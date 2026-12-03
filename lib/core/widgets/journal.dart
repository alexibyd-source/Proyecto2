import 'package:material_ui/material_ui.dart';

import '../constants/branding.dart';
import 'glass_surface.dart';
import 'travel_appearance.dart';

export 'travel_appearance.dart' show GlassMenuButton;

const navy = Color(0xff142e37);
const onDark = Color(0xfffcfdfa);
const butter = Color(0xffffd77b);
const poster = 'assets/images/lisboa.jpg';

extension TravelThemeContext on BuildContext {
  ColorScheme get travelColors => Theme.of(this).colorScheme;
}

TextStyle display(double size, {Color? color}) => TextStyle(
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
);

ThemeData travelTheme([Brightness brightness = Brightness.light]) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xff176054),
        brightness: brightness,
      ).copyWith(
        primary: dark ? const Color(0xffa4dcc7) : const Color(0xff176054),
        onPrimary: dark ? const Color(0xff102f28) : Colors.white,
        primaryContainer: dark
            ? const Color(0xff22413a)
            : const Color(0xffe0f0e7),
        onPrimaryContainer: dark
            ? const Color(0xffbcf0da)
            : const Color(0xff144c40),
        surface: dark ? const Color(0xff17282e) : onDark,
        onSurface: dark ? const Color(0xffedf5f2) : navy,
        onSurfaceVariant: dark
            ? const Color(0xffb7cbc4)
            : const Color(0xff4c6263),
        surfaceContainerLowest: dark ? const Color(0xff0f1b20) : Colors.white,
        surfaceContainerLow: dark
            ? const Color(0xff14242b)
            : const Color(0xfffafbf8),
        surfaceContainer: dark
            ? const Color(0xff1d3036)
            : const Color(0xfff3f5f2),
        surfaceContainerHigh: dark
            ? const Color(0xff233940)
            : const Color(0xffeaf0eb),
        surfaceContainerHighest: dark
            ? const Color(0xff2b4449)
            : const Color(0xffe0f0e7),
        outline: dark ? const Color(0xff849e95) : const Color(0xff738783),
        outlineVariant: dark
            ? const Color(0xff385158)
            : const Color(0xffdbe3dd),
        secondary: dark ? butter : const Color(0xffa53d2a),
        error: dark ? const Color(0xffffb6a4) : const Color(0xffa53d2a),
        onError: dark ? const Color(0xff46190f) : Colors.white,
        errorContainer: dark
            ? const Color(0xff4c2b27)
            : const Color(0xfff7e9df),
      );
  final rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(17),
  );
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'DMSans',
    colorScheme: scheme,
  );
  OutlineInputBorder outline(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: color, width: width),
      );
  return base.copyWith(
    scaffoldBackgroundColor: dark
        ? const Color(0xff101c22)
        : const Color(0xfff3f5f2),
    textTheme: base.textTheme
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface)
        .copyWith(
          headlineLarge: display(44, color: scheme.onSurface),
          headlineMedium: display(34, color: scheme.onSurface),
          titleLarge: display(26, color: scheme.onSurface),
          titleMedium: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
        ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      labelStyle: TextStyle(
        color: scheme.onSurfaceVariant,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 17, vertical: 16),
      border: outline(scheme.outlineVariant),
      enabledBorder: outline(dark ? scheme.outline : scheme.outlineVariant),
      focusedBorder: outline(scheme.primary, 2),
      errorBorder: outline(scheme.error),
      focusedErrorBorder: outline(scheme.error, 2),
    ),
    appBarTheme: AppBarThemeData(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: display(24, color: scheme.onSurface),
      centerTitle: false,
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 5),
      shape: rounded.copyWith(side: BorderSide(color: scheme.outlineVariant)),
      clipBehavior: Clip.antiAlias,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: scheme.primary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
      titleTextStyle: TextStyle(
        fontFamily: 'DMSans',
        fontSize: 17,
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: 'DMSans',
        fontSize: 14,
        color: scheme.onSurfaceVariant,
        height: 1.48,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surface,
      shape: rounded.copyWith(side: BorderSide(color: scheme.outlineVariant)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surface,
      shape: rounded,
      titleTextStyle: display(28, color: scheme.onSurface),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: navy,
      contentTextStyle: const TextStyle(color: onDark),
      actionTextColor: butter,
      behavior: SnackBarBehavior.floating,
      shape: rounded,
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: WidgetStateProperty.all(scheme.outline),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: scheme.primary,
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
      highlighted = false,
      _look = _ButtonLook.primary;
  const JournalButton.icon({
    super.key,
    required Widget label,
    required this.icon,
    required this.onPressed,
    this.highlighted = false,
  }) : child = label,
       _look = _ButtonLook.primary;
  const JournalButton.outline({
    super.key,
    required Widget label,
    required this.icon,
    required this.onPressed,
  }) : child = label,
       highlighted = false,
       _look = _ButtonLook.outline;
  const JournalButton.link({
    super.key,
    required this.child,
    required this.onPressed,
  }) : icon = null,
       highlighted = false,
       _look = _ButtonLook.link;

  final Widget child;
  final Widget? icon;
  final VoidCallback? onPressed;
  final bool highlighted;
  final _ButtonLook _look;

  @override
  Widget build(BuildContext context) {
    final primary = _look == _ButtonLook.primary;
    final link = _look == _ButtonLook.link;
    final colors = context.travelColors;
    final glass = !link && useIOSGlass(context);
    final fill = primary
        ? (highlighted ? butter : colors.primary)
        : (link ? Colors.transparent : colors.surface);
    final fg = highlighted
        ? navy
        : (primary ? colors.onPrimary : colors.onSurface);
    final border = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(glass ? 23 : 13),
      side: !glass && _look == _ButtonLook.outline
          ? BorderSide(color: colors.outlineVariant)
          : BorderSide.none,
    );
    final button = Material(
      color: glass ? Colors.transparent : fill,
      shape: border,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        customBorder: border,
        hoverColor: highlighted
            ? const Color(0x15142e37)
            : (primary
                  ? colors.onPrimary.withValues(alpha: .12)
                  : colors.primaryContainer),
        focusColor: highlighted
            ? const Color(0x24142e37)
            : (primary
                  ? colors.onPrimary.withValues(alpha: .24)
                  : colors.primaryContainer),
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
    );
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: Opacity(
        opacity: onPressed == null ? .5 : 1,
        child: glass
            ? GlassSurface(
                tint: fill.withValues(alpha: primary ? .89 : .64),
                radius: 23,
                child: button,
              )
            : button,
      ),
    );
  }
}

Duration travelMotion(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

class TravelReveal extends StatelessWidget {
  const TravelReveal({super.key, required this.child, this.milliseconds = 290});

  final Widget child;
  final int milliseconds;

  @override
  Widget build(BuildContext context) {
    final duration = travelMotion(context, milliseconds);
    if (duration == Duration.zero) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, progress, child) => Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: Offset(0, 10 * (1 - progress)),
          child: child,
        ),
      ),
    );
  }
}

class TravelBackdrop extends StatelessWidget {
  const TravelBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff102733), Color(0xff143d46), Color(0xff206356)],
      ),
    ),
    child: CustomPaint(painter: const _RoutePattern(), child: child),
  );
}

class _RoutePattern extends CustomPainter {
  const _RoutePattern();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final start = Offset(w * .08, h * .88);
    final finish = Offset(w * .88, h * .23);
    final route = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(w * .31, h * .30, w * .62, h * 1.04, finish.dx, finish.dy);
    final dots = Paint()..color = const Color(0x66ffd77b);
    for (final section in route.computeMetrics()) {
      for (var distance = 6.0; distance < section.length - 6; distance += 9) {
        canvas.drawCircle(
          section.getTangentForOffset(distance)!.position,
          1.3,
          dots,
        );
      }
    }
    for (final stop in [start, finish]) {
      canvas.drawCircle(stop, 4, dots);
      canvas.drawCircle(
        stop,
        10,
        Paint()
          ..color = const Color(0x42ffd77b)
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_RoutePattern oldDelegate) => false;
}

class LisboaIllustration extends StatefulWidget {
  const LisboaIllustration({super.key, this.semanticLabel});

  final String? semanticLabel;

  @override
  State<LisboaIllustration> createState() => _LisboaIllustrationState();
}

class _LisboaIllustrationState extends State<LisboaIllustration> {
  bool hovered = false;

  @override
  Widget build(BuildContext context) {
    final duration = travelMotion(context, 520);
    return MouseRegion(
      onEnter: (_) => setState(() => hovered = true),
      onExit: (_) => setState(() => hovered = false),
      child: ClipRect(
        child: AnimatedScale(
          scale: hovered && duration != Duration.zero ? 1.065 : 1,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: Image.asset(
            poster,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            semanticLabel: widget.semanticLabel,
            excludeFromSemantics: widget.semanticLabel == null,
          ),
        ),
      ),
    );
  }
}

class TravelCover extends StatelessWidget {
  const TravelCover({
    super.key,
    required this.child,
    this.showImage = true,
    this.portrait = false,
  });

  final Widget child;
  final bool showImage, portrait;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(portrait ? 22 : 27),
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        const Positioned.fill(child: TravelBackdrop(child: SizedBox.expand())),
        if (showImage)
          Positioned.fill(
            left: portrait ? 0 : 175,
            child: Image.asset(
              poster,
              fit: BoxFit.cover,
              alignment: portrait
                  ? const Alignment(0, -.18)
                  : const Alignment(0, .28),
              excludeFromSemantics: true,
            ),
          ),
        if (showImage)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: portrait
                    ? const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, navy, navy],
                        stops: [0, .59, 1],
                      )
                    : const LinearGradient(
                        colors: [navy, Color(0xf2142e37), Color(0x00142e37)],
                        stops: [0, .47, .94],
                      ),
              ),
            ),
          ),
        child,
      ],
    ),
  );
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 35});
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * .25),
    child: Image.asset(
      'assets/images/viajetogether-mark.png',
      width: size,
      height: size,
      excludeFromSemantics: true,
    ),
  );
}

class Masthead extends StatelessWidget implements PreferredSizeWidget {
  const Masthead({super.key, this.actions = const [], this.back = false});
  final List<Widget> actions;
  final bool back;
  @override
  Size get preferredSize => const Size.fromHeight(68);
  @override
  Widget build(BuildContext context) => Material(
    color: context.travelColors.surface,
    child: SafeArea(
      bottom: false,
      child: Container(
        height: 68,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: context.travelColors.outlineVariant),
          ),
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
                  const BrandMark(),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      appName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: display(24),
                    ),
                  ),
                  const TravelThemeMenu(),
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
  Widget build(BuildContext context) {
    final glass = useIOSGlass(context);
    final button = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(glass ? 22 : 10),
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: IconTheme.merge(
              data: IconThemeData(
                size: 20,
                color: context.travelColors.onSurface,
              ),
              child: icon,
            ),
          ),
        ),
      ),
    );
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: glass
            ? GlassSurface(
                tint: context.travelColors.surface.withValues(alpha: .58),
                radius: 22,
                child: button,
              )
            : button,
      ),
    );
  }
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
      final compact = icons != null && constraints.maxWidth < 550;
      final colors = context.travelColors;
      return Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            mainAxisSize: icons == null ? MainAxisSize.min : MainAxisSize.max,
            children: [
              for (var index = 0; index < labels.length; index++)
                Flexible(
                  fit: icons == null ? FlexFit.loose : FlexFit.tight,
                  child: Semantics(
                    button: true,
                    selected: selected == index,
                    child: AnimatedContainer(
                      duration: travelMotion(context, 190),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        color: selected == index
                            ? colors.primaryContainer
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => onSelect(index),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 44),
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 0 : 13,
                              vertical: compact ? 6 : 8,
                            ),
                            child: Flex(
                              direction: compact
                                  ? Axis.vertical
                                  : Axis.horizontal,
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (icons != null) ...[
                                  Icon(
                                    icons![index],
                                    size: 19,
                                    color: selected == index
                                        ? colors.onPrimaryContainer
                                        : colors.onSurfaceVariant,
                                  ),
                                  SizedBox(
                                    width: compact ? 0 : 8,
                                    height: compact ? 3 : 0,
                                  ),
                                ],
                                Flexible(
                                  flex: compact ? 0 : 1,
                                  child: Text(
                                    labels[index],
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: compact ? 11 : 14,
                                      fontWeight: selected == index
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: selected == index
                                          ? colors.onPrimaryContainer
                                          : colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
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
                color: context.travelColors.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: IconTheme.merge(
                data: IconThemeData(
                  color: context.travelColors.onPrimaryContainer,
                  size: 22,
                ),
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
                  style: TextStyle(
                    fontFamily: 'DMSans',
                    fontSize: 16,
                    color: context.travelColors.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                  child: title,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  DefaultTextStyle(
                    style: TextStyle(
                      fontFamily: 'DMSans',
                      fontSize: 14,
                      height: 1.45,
                      color: context.travelColors.onSurfaceVariant,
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
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(26),
    child: SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const LisboaIllustration(
            semanticLabel: 'Ilustración de un tranvía amarillo en Lisboa',
          ),
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xe5102733)],
                  stops: [.48, 1],
                ),
              ),
            ),
          ),
          Positioned(
            left: 18,
            right: 18,
            bottom: 17,
            child: Row(
              children: [
                const Icon(Icons.place_outlined, color: butter, size: 19),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    'Lisboa, Portugal',
                    style: display(height < 170 ? 23 : 32, color: onDark),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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
        color: value
            ? context.travelColors.primaryContainer
            : context.travelColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: value
                ? context.travelColors.primary
                : context.travelColors.outlineVariant,
          ),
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
              color: value
                  ? context.travelColors.primary
                  : context.travelColors.surface,
              border: Border.all(
                color: value
                    ? context.travelColors.primary
                    : context.travelColors.outline,
              ),
            ),
            child: value
                ? Icon(
                    Icons.check,
                    color: context.travelColors.onPrimary,
                    size: 19,
                  )
                : null,
          ),
        ),
      ),
    ),
  );
}
