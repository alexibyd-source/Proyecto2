import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/journal.dart';
import '../../../core/widgets/travel_appearance.dart';

enum TripSection {
  agenda('Agenda', 'Plan del viaje', Icons.calendar_month_rounded),
  expenses(
    'Gastos',
    'Reparto de gastos',
    Icons.account_balance_wallet_outlined,
  ),
  documents('Documentos', 'Archivos del viaje', Icons.folder_open_rounded),
  members('Miembros', 'Equipo del viaje', Icons.groups_outlined);

  const TripSection(this.label, this.title, this.icon);

  final String label, title;
  final IconData icon;
}

class TripNavigation extends StatelessWidget {
  const TripNavigation({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.side,
  });

  final TripSection selected;
  final ValueChanged<TripSection> onSelect;
  final bool side;

  @override
  Widget build(BuildContext context) {
    final glass = useIOSGlass(context);
    final menu = side ? _sideMenu(context, glass) : _bottomMenu(context, glass);
    final radius = BorderRadius.circular(glass ? 27 : 22);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Secciones del viaje',
      child: FocusTraversalGroup(
        child: Material(
          borderRadius: radius,
          color: glass ? Colors.transparent : navy,
          elevation: 3,
          shadowColor: const Color(0x38142e37),
          clipBehavior: Clip.antiAlias,
          child: glass
              ? BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      border: Border.all(color: const Color(0x66ffffff)),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xd82a5257),
                          Color(0xec122f38),
                          Color(0xe01c4344),
                        ],
                      ),
                    ),
                    child: menu,
                  ),
                )
              : TravelBackdrop(child: menu),
        ),
      ),
    );
  }

  Widget _sideMenu(BuildContext context, bool glass) => Padding(
    padding: const EdgeInsets.all(9),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(13, 10, 13, 12),
          child: Text(
            'Secciones',
            style: smallLabel.copyWith(color: const Color(0xffcae2d9)),
          ),
        ),
        for (final section in TripSection.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: AnimatedContainer(
              duration: travelMotion(context, 210),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: selected == section
                    ? (glass
                          ? const Color(0x32ffffff)
                          : const Color(0xb92f6a60))
                    : Colors.transparent,
                border: Border.all(
                  color: selected == section
                      ? (glass
                            ? const Color(0x75ffffff)
                            : const Color(0x70ffd77b))
                      : Colors.transparent,
                ),
                borderRadius: BorderRadius.circular(15),
              ),
              child: _target(
                section,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(9, 8, 8, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 37,
                        height: 37,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected == section
                              ? butter
                              : const Color(0x19ffffff),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          section.icon,
                          size: 20,
                          color: selected == section ? navy : onDark,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          section.label,
                          style: TextStyle(
                            color: onDark,
                            fontSize: 14,
                            fontWeight: selected == section
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                      AnimatedOpacity(
                        duration: travelMotion(context, 180),
                        opacity: selected == section ? 1 : 0,
                        child: const Icon(
                          Icons.arrow_forward_rounded,
                          size: 16,
                          color: butter,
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

  Widget _bottomMenu(BuildContext context, bool glass) => Padding(
    padding: const EdgeInsets.all(5),
    child: Stack(
      children: [
        Positioned.fill(
          child: AnimatedAlign(
            alignment: Alignment(
              -1 + 2 * selected.index / (TripSection.values.length - 1),
              0,
            ),
            duration: travelMotion(context, 250),
            curve: Curves.easeOutCubic,
            child: FractionallySizedBox(
              widthFactor: 1 / TripSection.values.length,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: glass
                      ? const Color(0x32ffffff)
                      : const Color(0xff28564f),
                  border: Border.all(
                    color: glass
                        ? const Color(0x75ffffff)
                        : const Color(0x70ffd77b),
                  ),
                  borderRadius: BorderRadius.circular(glass ? 22 : 15),
                ),
              ),
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final section in TripSection.values)
              Expanded(
                child: _target(
                  section,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 8,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedScale(
                          scale: selected == section ? 1.1 : 1,
                          duration: travelMotion(context, 210),
                          child: Icon(
                            section.icon,
                            size: 21,
                            color: selected == section ? butter : onDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          section.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: selected == section
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: onDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _target(TripSection section, {required Widget child}) => Semantics(
    selected: selected == section,
    button: true,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => onSelect(section),
        borderRadius: BorderRadius.circular(15),
        hoverColor: const Color(0x1fffffff),
        focusColor: const Color(0x30ffffff),
        child: child,
      ),
    ),
  );
}
