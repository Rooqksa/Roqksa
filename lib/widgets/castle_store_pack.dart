// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

class CastleStorePack extends StatelessWidget {
  const CastleStorePack({super.key});

  static const _asset = 'assets/tribes/castle-store-pack.webp';
  static const _title = 'باقة همس الخليج';
  static const _price = 'شراء بـ 250 ريال';

  void _showDetails(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(start: 16),
                    child: Text(_title),
                  ),
                ),
                IconButton(
                  tooltip: 'إغلاق',
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Flexible(
              child: InteractiveViewer(
                maxScale: 3,
                child: Image.asset(
                  _asset,
                  fit: BoxFit.contain,
                  semanticLabel:
                      '١٠٠ ألف من القمح والخشب والحجر لكل مورد. '
                      '١٠ آلاف من الفرسان والمشاة والرماة والمجانيق لكل نوع. '
                      'تسريعات ٣٠ دقيقة، ساعة، ٨ ساعات، ١٢ ساعة، '
                      '٣٠٠ دقيقة، ٣٠ ساعة، و١٠ أيام.',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Card(
        color: const Color(0xFF211B17),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF6A5438)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: Image.asset(
                      _asset,
                      width: 68,
                      height: 94,
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const Text('موارد وتسريعات وجيش'),
                        TextButton(
                          onPressed: () => _showDetails(context),
                          child: const Text('عرض التفاصيل'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              FilledButton(
                onPressed: null,
                style: FilledButton.styleFrom(
                  disabledBackgroundColor: const Color(0xFF453721),
                  disabledForegroundColor: const Color(0xFFF5D391),
                ),
                child: const Text(_price),
              ),
              const Text('الدفع غير متاح حاليًا', textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    ),
  );
}
