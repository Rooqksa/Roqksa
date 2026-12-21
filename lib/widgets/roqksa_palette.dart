// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

class RoqksaPalette {
  static const burgundy = RoqksaPalette(
      'خمري', Color(0xFF24080F), Color(0xFF3A1119), Color(0xFFF3B8A6));
  static const lavender = RoqksaPalette(
      'خزامى', Color(0xFF211632), Color(0xFF38284C), Color(0xFFDCC2FF));
  static const emerald = RoqksaPalette(
      'زمردي', Color(0xFF071F19), Color(0xFF10362B), Color(0xFFA0E8CA));
  static const navy = RoqksaPalette(
      'كحلي', Color(0xFF0B1729), Color(0xFF182B47), Color(0xFFAFD7F7));
  static const copper = RoqksaPalette(
      'نحاسي', Color(0xFF25150F), Color(0xFF42261B), Color(0xFFFFCDA8));
  static const charcoal = RoqksaPalette(
      'فحمي', Color(0xFF15171D), Color(0xFF262A33), Color(0xFFE1E4EE));

  static const values = [burgundy, lavender, emerald, navy, copper, charcoal];
  static const studio = RoqksaPalette(
      'كحلي وفحمي', Color(0xFF0D1424), Color(0xFF1B1C23), Color(0xFF22E6C8),
      text: Colors.white, chromeColor: Color(0xFF0A0F1F));

  const RoqksaPalette(this.label, this.background, this.panel, this.accent,
      {this.text, this.chromeColor});

  final Color? text;
  final Color? chromeColor;
  Color get chrome => chromeColor ?? background;

  String get name => identical(this, studio) ? 'studio' : const [
        'burgundy',
        'lavender',
        'emerald',
        'navy',
        'copper',
        'charcoal'
      ][values.indexOf(this)];

  final String label;
  final Color background;
  final Color panel;
  final Color accent;

  Color get ink => text ?? Color.lerp(accent, Colors.white, .76)!;
  Color get muted => Color.lerp(ink, panel, .30)!;
  Color get line => Color.lerp(panel, accent, .28)!;
  Color get field => this == burgundy
      ? const Color(0xFF4A1721)
      : Color.lerp(panel, accent, .11)!;
  Color get selected => Color.lerp(panel, accent, .25)!;

  static RoqksaPalette fromId(Object? value) => values.firstWhere(
        (palette) => palette.name == value,
        orElse: () => studio,
      );

  static RoqksaPalette of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<RoqksaPaletteScope>()
          ?.palette ??
      studio;
}

class RoqksaPaletteScope extends InheritedWidget {
  const RoqksaPaletteScope({
    super.key,
    required this.palette,
    required super.child,
  });

  final RoqksaPalette palette;

  @override
  bool updateShouldNotify(RoqksaPaletteScope oldWidget) =>
      oldWidget.palette != palette;
}
