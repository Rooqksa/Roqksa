// ignore_for_file: deprecated_member_use

import 'page_colors.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/room_gift_service.dart';
import '../services/room_gift_catalog.dart';
import 'room_gift_art.dart';
import 'profile_reference_panel.dart';
import 'royal_public_profile.dart';

class ReceivedProfileGifts extends StatefulWidget {
  const ReceivedProfileGifts({
    super.key,
    required this.uid,
    this.gallery = false,
    this.reference = false,
    this.compact = false,
    this.pearl = false,
    this.onSend,
  });

  final String uid;
  final bool gallery;
  final bool reference;
  final bool compact;
  final bool pearl;
  final VoidCallback? onSend;

  @override
  State<ReceivedProfileGifts> createState() => _ReceivedProfileGiftsState();
}

class _ReceivedProfileGiftsState extends State<ReceivedProfileGifts> {
  late final _recent = receivedProfileGifts(widget.uid).limit(6).snapshots();

  @override
  Widget build(BuildContext context) => widget.reference
      ? StreamBuilder(
          stream: _recent,
          builder: (context, snapshot) {
            final gifts = snapshot.data?.docs;
            if (widget.compact) {
              return RoyalProfileCollectionCard(
                title: 'الهدايا المستلمة',
                icon: Icons.card_giftcard_outlined,
                onOpen: gifts == null || gifts.isEmpty
                    ? null
                    : () => openReceivedProfileGifts(context, widget.uid),
                child: snapshot.hasError
                    ? const Text(
                        'تعذر عرض الهدايا',
                        textAlign: TextAlign.center,
                      )
                    : gifts == null
                    ? const LinearProgressIndicator()
                    : gifts.isEmpty
                    ? const Text(
                        'لا توجد هدايا بعد',
                        textAlign: TextAlign.center,
                      )
                    : Row(
                        children: [
                          for (final gift in gifts.take(3))
                            Expanded(
                              child: _GiftPreview(
                                symbol: gift.data()['gift'] as String,
                                designId: gift.data()['design'] as int?,
                                reference: true,
                                compact: true,
                                showName: false,
                              ),
                            ),
                        ],
                      ),
              );
            }
            return _ReferenceGiftGallery(
              gifts: gifts?.take(3).map((gift) => gift.data()).toList(),
              hasError: snapshot.hasError,
              onViewAll: gifts == null || gifts.isEmpty
                  ? null
                  : () => openReceivedProfileGifts(context, widget.uid),
              onSend: widget.onSend,
            );
          },
        )
      : Card(
          margin: const EdgeInsets.only(top: 12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: StreamBuilder(
              stream: _recent,
              builder: (context, snapshot) {
                final gifts = snapshot.data?.docs;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.card_giftcard_outlined),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'الهدايا المستلمة',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (gifts != null && gifts.isNotEmpty)
                          TextButton(
                            onPressed: () =>
                                openReceivedProfileGifts(context, widget.uid),
                            child: const Text('عرض الكل'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (snapshot.hasError)
                      const Text('تعذر عرض الهدايا الآن.')
                    else if (gifts == null)
                      const LinearProgressIndicator()
                    else if (gifts.isEmpty)
                      const Text('لا توجد هدايا مستلمة حتى الآن.')
                    else if (widget.gallery)
                      GridView.count(
                        crossAxisCount: widget.pearl ? 4 : 3,
                        crossAxisSpacing: 6,
                        mainAxisSpacing: 6,
                        childAspectRatio: 0.88,
                        physics: const NeverScrollableScrollPhysics(),
                        shrinkWrap: true,
                        children: [
                          for (final gift in gifts.take(widget.pearl ? 4 : 3))
                            _GiftPreview(
                              symbol: gift.data()['gift'] as String,
                              designId: gift.data()['design'] as int?,
                            ),
                        ],
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final gift in gifts)
                            Chip(
                              avatar: Text(gift.data()['gift'] as String),
                              label: Text(
                                RoomGiftDesign.find(
                                      gift.data()['design'] as int?,
                                    )?.name ??
                                    roomGiftName(gift.data()['gift'] as String),
                              ),
                            ),
                        ],
                      ),
                    if (widget.onSend != null) ...[
                      const SizedBox(height: 9),
                      FilledButton.icon(
                        icon: const Icon(Icons.card_giftcard),
                        label: const Text('إرسال هدية'),
                        onPressed: widget.onSend,
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        );
}

class _ReferenceGiftGallery extends StatelessWidget {
  const _ReferenceGiftGallery({
    required this.gifts,
    required this.hasError,
    this.onViewAll,
    this.onSend,
  });

  final List<Map<String, dynamic>>? gifts;
  final bool hasError;
  final VoidCallback? onViewAll;
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) {
    final items = gifts;
    return ProfileReferencePanel(
      title: 'الهدايا المستلمة',
      trailing: onViewAll == null
          ? null
          : TextButton(onPressed: onViewAll, child: const Text('عرض الكل')),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasError)
              const Text('تعذر عرض الهدايا الآن.')
            else if (items == null)
              const LinearProgressIndicator()
            else if (items.isEmpty) ...[
              const Opacity(
                opacity: .57,
                child: ExcludeSemantics(
                  child: Row(
                    children: [
                      Expanded(
                        child: _GiftPreview(
                          symbol: '👑',
                          reference: true,
                          showName: false,
                        ),
                      ),
                      Expanded(
                        child: _GiftPreview(
                          symbol: '🚗',
                          reference: true,
                          showName: false,
                        ),
                      ),
                      Expanded(
                        child: _GiftPreview(
                          symbol: '🌹',
                          reference: true,
                          showName: false,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 3),
              const Text(
                'لا توجد هدايا مستلمة حتى الآن.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12),
              ),
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final gift in items)
                    Expanded(
                      child: _GiftPreview(
                        symbol: gift['gift'] as String,
                        designId: gift['design'] as int?,
                        reference: true,
                      ),
                    ),
                  for (var index = items.length; index < 3; index++)
                    const Spacer(),
                ],
              ),
            const SizedBox(height: 9),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: ProfileReferencePanel.gold),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: onSend == null
                      ? const [Color(0xFF9E784E), Color(0xFF755033)]
                      : const [
                          Color(0xFFF4CD83),
                          Color(0xFFC4893E),
                          Color(0xFFA16A2F),
                        ],
                ),
              ),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF34100F),
                  disabledForegroundColor: const Color(0xFF28110C),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                icon: const Icon(Icons.card_giftcard_rounded),
                label: const Text('إرسال هدية'),
                onPressed: onSend,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GiftPreview extends StatelessWidget {
  const _GiftPreview({
    required this.symbol,
    this.reference = false,
    this.showName = true,
    this.compact = false,
    this.designId,
  });

  final String symbol;
  final int? designId;
  final bool reference;
  final bool showName;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final design = RoomGiftDesign.find(designId);
    if (design != null) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          RoomGiftArt(
            design: design,
            size: compact
                ? 32
                : reference
                ? 70
                : 44,
          ),
          if (showName)
            Text(
              design.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
        ],
      );
    }
    final image = switch (symbol) {
      '🌹' => 'rose',
      '🚗' => 'car',
      '👑' => 'crown',
      _ => null,
    };
    if (reference) {
      return Column(
        children: [
          SizedBox(
            height: compact ? 36 : 81,
            child: image == null
                ? Center(
                    child: Text(
                      symbol,
                      style: TextStyle(fontSize: compact ? 22 : 36),
                    ),
                  )
                : Image.asset(
                    'assets/profile/gift-$image.webp',
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
          ),
          if (showName)
            Text(
              roomGiftName(symbol),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: image == null
                ? ColoredBox(
                    color: const Color(0xFF4D1424),
                    child: Center(
                      child: Text(symbol, style: const TextStyle(fontSize: 24)),
                    ),
                  )
                : Image.asset(
                    'assets/profile/gift-$image.webp',
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          roomGiftName(symbol),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12),
        ),
      ],
    );
  }
}

void openReceivedProfileGifts(BuildContext context, String uid) {
  Navigator.of(context).push<void>(
    ThemedPageRoute(page: 'ReceivedGiftsHistory',builder: (_) => _ReceivedGiftsHistory(uid: uid)),
  );
}

class _ReceivedGiftsHistory extends StatefulWidget {
  const _ReceivedGiftsHistory({required this.uid});

  final String uid;

  @override
  State<_ReceivedGiftsHistory> createState() => _ReceivedGiftsHistoryState();
}

class _ReceivedGiftsHistoryState extends State<_ReceivedGiftsHistory> {
  static const _pageSize = 40;
  late final _query = receivedProfileGifts(widget.uid);
  final _gifts = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
  bool _loading = false;
  bool _hasMore = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadNext();
  }

  Future<void> _loadNext() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page =
          await (_gifts.isEmpty
                  ? _query
                  : _query.startAfterDocument(_gifts.last))
              .limit(_pageSize)
              .get();
      if (!mounted) return;
      setState(() {
        _gifts.addAll(page.docs);
        _hasMore = page.docs.length == _pageSize;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('الهدايا المستلمة')),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 10),
          itemCount: _gifts.length + 1,
          itemBuilder: (context, index) {
            if (index < _gifts.length) {
              final data = _gifts[index].data();
              final gift = data['gift'] as String;
              final date = (data['createdAt'] as Timestamp?)
                  ?.toDate()
                  .toLocal();
              final design = RoomGiftDesign.find(data['design'] as int?);
              return ListTile(
                leading: design == null
                    ? Text(gift, style: const TextStyle(fontSize: 28))
                    : RoomGiftArt(design: design, size: 42),
                title: Text(design?.name ?? roomGiftName(gift)),
                subtitle: date == null
                    ? null
                    : Text(
                        MaterialLocalizations.of(context)
                            .formatMediumDate(date),
                      ),
              );
            }
            return Center(
              child: _loading
                  ? const CircularProgressIndicator()
                  : _failed
                  ? TextButton(
                      onPressed: _loadNext,
                      child: const Text('تعذر التحميل. أعد المحاولة'),
                    )
                  : _hasMore
                  ? TextButton(
                      onPressed: _loadNext,
                      child: const Text('عرض المزيد'),
                    )
                  : _gifts.isEmpty
                  ? const Text('لا توجد هدايا مستلمة حتى الآن.')
                  : const SizedBox.shrink(),
            );
          },
        ),
      ),
    ),
  );
}
