// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/tribe_city_service.dart';
import 'najdi_castle_ui.dart';

class CastleDetailCard extends StatelessWidget {
  const CastleDetailCard({
    super.key,
    required this.name,
    required this.artwork,
    required this.level,
    this.secondary = false,
    this.onPrimary,
    this.primaryLabel,
    this.onClose,
  });

  final String name;
  final String artwork;
  final int? level;
  final bool secondary;
  final VoidCallback? onPrimary;
  final String? primaryLabel;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: NajdiHudPanel(
      parchment: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 15, 14, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    artwork,
                    width: 78,
                    height: 68,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF34210D),
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (level case final rank?)
                        NajdiHudPanel(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            child: Text(
                              CastleRank.label(rank),
                              style: const TextStyle(
                                color: Color(0xFFFFEAC1),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      if (secondary)
                        const Text(
                          'القلعة الثانية',
                          style: TextStyle(color: Color(0xFF77501E)),
                        ),
                    ],
                  ),
                ),
                if (onClose != null)
                  IconButton(
                    tooltip: 'إغلاق تفاصيل القلعة',
                    onPressed: onClose,
                    icon: const Icon(Icons.close, color: Color(0xFF77501E)),
                  ),
              ],
            ),
            if (primaryLabel != null) ...[
              const SizedBox(height: 8),
              NajdiHudPanel(
                gold: true,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onPrimary,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 8,
                      ),
                      child: Text(
                        primaryLabel!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: onPrimary == null
                              ? const Color(0xFF78613C)
                              : const Color(0xFF352309),
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
