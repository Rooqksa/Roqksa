// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/tribe_city_service.dart';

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
    child: Material(
      color: const Color(0xFFFFF0D2),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFB68036)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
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
                    width: 58,
                    height: 58,
                    fit: BoxFit.cover,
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
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        [
                          secondary ? 'القلعة الثانية' : 'القلعة الأولى',
                          if (level case final rank?) CastleRank.label(rank),
                        ].join(' · '),
                        style: const TextStyle(
                          color: Color(0xFF77501E),
                          fontWeight: FontWeight.w700,
                        ),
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
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFFC34D),
                  foregroundColor: const Color(0xFF352309),
                  minimumSize: const Size.fromHeight(44),
                ),
                onPressed: onPrimary,
                child: Text(primaryLabel!),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
