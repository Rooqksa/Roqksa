// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

const _background = Color(0xFF27060D);
const _surface = Color(0xFF450F1B);
const _copper = Color(0xFF92513D);
const _gold = Color(0xFFF1BC71);
const _cream = Color(0xFFFFEBD1);
const _buttonInk = Color(0xFF36110B);
const _panelShape = BeveledRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(9)),
);
const _outlinedPanel = BeveledRectangleBorder(
  side: BorderSide(color: _copper),
  borderRadius: BorderRadius.all(Radius.circular(9)),
);

ThemeData tribeShieldTheme(ThemeData parent) => parent.copyWith(
  scaffoldBackgroundColor: _background,
  dividerColor: _copper,
  colorScheme: parent.colorScheme.copyWith(
    primary: _gold,
    onPrimary: _buttonInk,
    surface: _background,
    onSurface: _cream,
    onSurfaceVariant: const Color(0xFFE9CCB3),
    surfaceContainerHigh: _surface,
    surfaceContainerHighest: _surface,
    outline: _copper,
    outlineVariant: _copper,
    secondaryContainer: const Color(0xFF58322D),
    onSecondaryContainer: _cream,
  ),
  appBarTheme: parent.appBarTheme.copyWith(
    centerTitle: true,
    elevation: 0,
    scrolledUnderElevation: 0,
    backgroundColor: _background,
    foregroundColor: _cream,
    titleTextStyle: const TextStyle(
      color: _cream,
      fontSize: 24,
      fontWeight: FontWeight.w800,
    ),
  ),
  cardTheme: parent.cardTheme.copyWith(
    margin: const EdgeInsets.only(bottom: 10),
    elevation: 0,
    color: _surface,
    surfaceTintColor: Colors.transparent,
    shape: _outlinedPanel,
    clipBehavior: Clip.antiAlias,
  ),
  listTileTheme: parent.listTileTheme.copyWith(
    iconColor: _gold,
    textColor: _cream,
    titleTextStyle: const TextStyle(
      color: _cream,
      fontSize: 16,
      fontWeight: FontWeight.w700,
    ),
    subtitleTextStyle: const TextStyle(color: _cream, fontSize: 13),
  ),
  expansionTileTheme: const ExpansionTileThemeData(
    iconColor: _gold,
    collapsedIconColor: _gold,
    textColor: _cream,
    collapsedTextColor: _cream,
    shape: Border(),
    collapsedShape: Border(),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      foregroundColor: _buttonInk,
      backgroundColor: _gold,
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      shape: _panelShape,
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: _gold,
      side: const BorderSide(color: _copper),
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      shape: _panelShape,
    ),
  ),
);

class TribeShieldBanner extends StatelessWidget {
  const TribeShieldBanner({super.key, required this.name, required this.level});

  final String name;
  final String level;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Divider(height: 1, color: _copper),
      const AspectRatio(
        aspectRatio: 852 / 464,
        child: Image(
          image: AssetImage('assets/tribes/tribe-shield.webp'),
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 5, 12, 12),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 4,
          children: [
            Text(
              name,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _cream,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(level, style: const TextStyle(color: _gold, fontSize: 13)),
          ],
        ),
      ),
    ],
  );
}
