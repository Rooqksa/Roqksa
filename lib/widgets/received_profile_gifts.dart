// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/room_gift_service.dart';

class ReceivedProfileGifts extends StatefulWidget {
  const ReceivedProfileGifts({
    super.key,
    required this.uid,
    this.gallery = false,
    this.onSend,
  });

  final String uid;
  final bool gallery;
  final VoidCallback? onSend;

  @override
  State<ReceivedProfileGifts> createState() => _ReceivedProfileGiftsState();
}

class _ReceivedProfileGiftsState extends State<ReceivedProfileGifts> {
  late final _recent = receivedProfileGifts(widget.uid).limit(6).snapshots();

  @override
  Widget build(BuildContext context) => Card(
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
                  crossAxisCount: 3,
                  crossAxisSpacing: 6,
                  mainAxisSpacing: 6,
                  childAspectRatio: 0.88,
                  physics: const NeverScrollableScrollPhysics(),
                  shrinkWrap: true,
                  children: [
                    for (final gift in gifts.take(3))
                      _GiftPreview(symbol: gift.data()['gift'] as String),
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

class _GiftPreview extends StatelessWidget {
  const _GiftPreview({required this.symbol});

  final String symbol;

  @override
  Widget build(BuildContext context) {
    final image = switch (symbol) {
      '🌹' => 'rose',
      '🚗' => 'car',
      '👑' => 'crown',
      _ => null,
    };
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
    MaterialPageRoute(builder: (_) => _ReceivedGiftsHistory(uid: uid)),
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
              return ListTile(
                leading: Text(gift, style: const TextStyle(fontSize: 28)),
                title: Text(roomGiftName(gift)),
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
