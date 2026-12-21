// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'roqksa_palette.dart';

abstract final class BurgundyTheme {
  static const background = Color(0xFF24080F);
  static const panel = Color(0xFF3A1119);
  static const field = Color(0xFF4A1721);
  static const ink = Color(0xFFFFE9D9);
  static const rose = Color(0xFFF3B8A6);
  static const line = Color(0xFF874650);
  static const muted = Color(0xFFD9AAA2);

  static const sheetShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    side: BorderSide(color: line),
  );

  static ThemeData of(BuildContext context, {RoqksaPalette? palette}) {
    final base = Theme.of(context);
    palette ??= RoqksaPalette.of(context);
    final background = palette.background;
    final panel = palette.panel;
    final field = palette.field;
    final ink = palette.ink;
    final rose = palette.accent;
    final line = palette.line;
    final muted = palette.muted;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: line),
    );
    return base.copyWith(
      scaffoldBackgroundColor: background,
      colorScheme: base.colorScheme.copyWith(
        brightness: Brightness.dark,
        primary: rose,
        onPrimary: background,
        primaryContainer: palette.selected,
        onPrimaryContainer: ink,
        secondary: rose,
        onSecondary: background,
        surface: panel,
        onSurface: ink,
        onSurfaceVariant: muted,
        outline: line,
        outlineVariant: palette.line,
      ),
      textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
      iconTheme: IconThemeData(color: rose),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: rose),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.chrome,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      navigationBarTheme: base.navigationBarTheme.copyWith(
        backgroundColor: palette.chrome,
        indicatorColor: palette.selected,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? rose : ink,
        )),
        labelTextStyle: WidgetStatePropertyAll(TextStyle(color: ink)),
      ),
      bottomNavigationBarTheme: base.bottomNavigationBarTheme.copyWith(
        backgroundColor: palette.chrome, selectedItemColor: rose, unselectedItemColor: ink,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: rose,
        unselectedLabelColor: muted,
        indicatorColor: rose,
        dividerColor: line,
      ),
      cardTheme: CardThemeData(
        color: panel,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: field,
        labelStyle: TextStyle(color: muted),
        hintStyle: TextStyle(color: muted),
        prefixIconColor: rose,
        enabledBorder: border,
        border: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: rose, width: 1.5),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: panel,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: rose),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: rose,
          foregroundColor: background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: rose),
      ),
      dividerTheme: DividerThemeData(color: line, thickness: 1),
      listTileTheme: ListTileThemeData(
        iconColor: rose,
        textColor: ink,
      ),
      popupMenuTheme: PopupMenuThemeData(color: panel),
    );
  }
}
