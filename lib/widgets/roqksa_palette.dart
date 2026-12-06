// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

enum RoqksaPalette {
  burgundy('خمري', Color(0xFF24080F), Color(0xFF3A1119), Color(0xFFF3B8A6)),
  lavender('خزامى', Color(0xFF211632), Color(0xFF38284C), Color(0xFFDCC2FF)),
  emerald('زمردي', Color(0xFF071F19), Color(0xFF10362B), Color(0xFFA0E8CA)),
  navy('كحلي', Color(0xFF0B1729), Color(0xFF182B47), Color(0xFFAFD7F7)),
  copper('نحاسي', Color(0xFF25150F), Color(0xFF42261B), Color(0xFFFFCDA8)),
  charcoal('فحمي', Color(0xFF15171D), Color(0xFF262A33), Color(0xFFE1E4EE));

  const RoqksaPalette(this.label, this.background, this.panel, this.accent);

  final String label;
  final Color background;
  final Color panel;
  final Color accent;

  Color get ink => Color.lerp(accent, Colors.white, .76)!;
  Color get muted => Color.lerp(accent, panel, .23)!;
  Color get line => Color.lerp(panel, accent, .28)!;
  Color get field => this == burgundy
      ? const Color(0xFF4A1721)
      : Color.lerp(panel, accent, .11)!;
  Color get selected => Color.lerp(panel, accent, .25)!;

  static RoqksaPalette fromId(Object? value) => values.firstWhere(
    (palette) => palette.name == value,
    orElse: () => burgundy,
  );

  static RoqksaPalette of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<RoqksaPaletteScope>()
          ?.palette ??
      burgundy;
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
