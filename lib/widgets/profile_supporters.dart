// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'page_colors.dart';

class ProfileSupporters extends StatelessWidget {
  const ProfileSupporters({super.key, required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => Navigator.of(context).push<void>(
      ThemedPageRoute(
        page: 'ProfileSupporters',
        builder: (_) => _SupporterRanking(uid: uid),
      ),
    ),
    child: const Text('عرض الترتيب', textAlign: TextAlign.center),
  );
}

class _SupporterRanking extends StatefulWidget {
  const _SupporterRanking({required this.uid});

  final String uid;

  @override
  State<_SupporterRanking> createState() => _SupporterRankingState();
}

typedef _Supporter = ({
  String uid,
  String name,
  BigInt coins,
  Timestamp? latest,
});

class _SupporterRankingState extends State<_SupporterRanking> {
  late var _ranking = _load();

  Future<List<_Supporter>> _load() async {
    const pageSize = 40;
    final query = FirebaseFirestore.instance
        .collection('receivedProfileGifts')
        .doc(widget.uid)
        .collection('gifts')
        .where('supportCoins', isGreaterThan: 0)
        .orderBy('supportCoins')
        .limit(pageSize);
    final totals = <String, _Supporter>{};
    QueryDocumentSnapshot<Map<String, dynamic>>? cursor;
    while (mounted) {
      final page =
          await (cursor == null ? query : query.startAfterDocument(cursor)).get(
            const GetOptions(source: Source.server),
          );
      for (final gift in page.docs) {
        final data = gift.data();
        final uid = data['supporterUid'];
        final coins = data['supportCoins'];
        if (uid is! String || uid.isEmpty || coins is! int || coins <= 0)
          continue;
        final previous = totals[uid];
        final when = data['createdAt'];
        final latest = when is Timestamp ? when : null;
        final replaceName =
            previous == null ||
            (latest != null &&
                (previous.latest == null ||
                    latest.compareTo(previous.latest!) > 0));
        final name = data['supporterName'];
        totals[uid] = (
          uid: uid,
          name: replaceName && name is String && name.trim().isNotEmpty
              ? name
              : previous?.name ?? 'عضو همس الخليج',
          coins: (previous?.coins ?? BigInt.zero) + BigInt.from(coins),
          latest: replaceName ? latest : previous?.latest,
        );
      }
      if (page.docs.length < pageSize) break;
      cursor = page.docs.last;
    }
    return totals.values.toList()..sort((a, b) {
      final byCoins = b.coins.compareTo(a.coins);
      if (byCoins != 0) return byCoins;
      final byName = a.name.compareTo(b.name);
      return byName == 0 ? a.uid.compareTo(b.uid) : byName;
    });
  }

  void _refresh() => setState(() => _ranking = _load());

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('الداعمون'),
        actions: [
          IconButton(
            onPressed: _refresh,
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder(
        future: _ranking,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: _refresh,
                child: const Text('تعذّر تحميل الترتيب · إعادة المحاولة'),
              ),
            );
          }
          final ranked = snapshot.data ?? const <_Supporter>[];
          if (ranked.isEmpty) {
            return const Center(child: Text('لا يوجد دعم مسجّل بالكونز بعد.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: ranked.length,
            itemBuilder: (context, index) {
              final supporter = ranked[index];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(child: Text('${index + 1}')),
                  title: Text(supporter.name),
                  trailing: Text('${supporter.coins} كونز'),
                ),
              );
            },
          );
        },
      ),
    ),
  );
}
