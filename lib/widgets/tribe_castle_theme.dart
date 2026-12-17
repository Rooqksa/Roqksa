// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

enum TribeCastleTheme {
  najd(
    1,
    'قلعة نجدية',
    Color(0xFF1A1121),
    Color(0xFF302039),
    Color(0xFFF2C477),
    Color(0xFF26180F),
    Color(0xFF79536E),
  ),
  mountain(
    2,
    'حصن جبلي',
    Color(0xFF081720),
    Color(0xFF132A36),
    Color(0xFF8BD6D4),
    Color(0xFF0D2C30),
    Color(0xFF6F8A94),
  ),
  coast(
    3,
    'قلعة ساحلية',
    Color(0xFF0A2423),
    Color(0xFF123A35),
    Color(0xFF9EE2CC),
    Color(0xFF10352F),
    Color(0xFF587D69),
  ),
  royal(
    4,
    'قلعة ملكية',
    Color(0xFF211226),
    Color(0xFF3B2448),
    Color(0xFFE9BDFF),
    Color(0xFF3A1644),
    Color(0xFF946BAC),
  );

  const TribeCastleTheme(
    this.id,
    this.label,
    this.background,
    this.surface,
    this.accent,
    this.onAccent,
    this.border,
  );

  static TribeCastleTheme forCastle(int? castle) =>
      castle != null && castle >= 1 && castle <= values.length
      ? values[castle - 1]
      : najd;

  final int id;
  final String label;
  final Color background;
  final Color surface;
  final Color accent;
  final Color onAccent;
  final Color border;

  String get selectionArt =>
      id <= 3 ? 'assets/tribes/castle-selection-$id.webp' : art;

  String get worldArt => 'assets/tribes/world-fantasy-castle-$id.webp';

  String get art => 'assets/tribes/tribe-banner-$id.webp';
  String get crest => 'assets/tribes/tribe-crest-$id.webp';

  ThemeData pageTheme(ThemeData parent) => parent.copyWith(
    scaffoldBackgroundColor: background,
    colorScheme: parent.colorScheme.copyWith(
      primary: accent,
      onPrimary: onAccent,
      surface: background,
      onSurface: const Color(0xFFFFF4DF),
      onSurfaceVariant: const Color(0xFFE3D8D0),
      surfaceContainerHigh: surface,
      surfaceContainerHighest: surface,
      outline: border,
      outlineVariant: border.withValues(alpha: .55),
    ),
    appBarTheme: parent.appBarTheme.copyWith(
      backgroundColor: background,
      foregroundColor: const Color(0xFFFFF4DF),
    ),
    cardTheme: parent.cardTheme.copyWith(color: surface),
  );
}

class TribeCastleBanner extends StatelessWidget {
  const TribeCastleBanner({
    super.key,
    required this.design,
    required this.title,
    this.subtitle,
    this.artwork,
  });

  final TribeCastleTheme design;
  final String title;
  final String? subtitle;
  final String? artwork;

  @override
  Widget build(BuildContext context) {
    final centered =
        design == TribeCastleTheme.najd || design == TribeCastleTheme.royal;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: design.background,
          border: Border.all(color: design.border),
          borderRadius: BorderRadius.circular(20),
        ),
        position: DecorationPosition.foreground,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            Positioned.fill(
              child: Image.asset(
                artwork ?? design.art,
                alignment:
                    artwork == null && design == TribeCastleTheme.mountain
                    ? Alignment.centerLeft
                    : Alignment.center,
                fit: artwork == null ? BoxFit.cover : BoxFit.contain,
                excludeFromSemantics: true,
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      design.background.withValues(alpha: .75),
                      design.background,
                    ],
                    stops: const [.25, .75, 1],
                  ),
                ),
              ),
            ),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 264),
              padding: const EdgeInsets.fromLTRB(20, 84, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: centered
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: [
                  Image.asset(
                    design.crest,
                    width: 78,
                    height: 78,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    textAlign: centered ? TextAlign.center : TextAlign.start,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 28,
                      color: Color(0xFFFFF4DF),
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  if (subtitle case final String detail) ...[
                    const SizedBox(height: 7),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: design.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: design.border),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        child: Text(
                          detail,
                          textAlign: centered
                              ? TextAlign.center
                              : TextAlign.start,
                          style: TextStyle(
                            color: design.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
