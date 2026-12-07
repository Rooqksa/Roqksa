// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/vip_service.dart';
import '../widgets/roqksa_palette.dart';
import '../widgets/room_member_avatar.dart';
import '../widgets/vip_avatar_frame.dart';
import 'vip_screen.dart';

class MallScreen extends StatefulWidget {
  const MallScreen({super.key, required this.uid, required this.memberId});

  final String uid;
  final String memberId;

  @override
  State<MallScreen> createState() => _MallScreenState();
}

class _MallScreenState extends State<MallScreen> {
  late final _profile = const VipService().watchProfile(widget.uid);
  late final _alias = FirebaseFirestore.instance
      .collection('memberAliases')
      .doc(widget.uid)
      .snapshots();

  Future<void> _copyId(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم نسخ الآيدي.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = RoqksaPalette.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: palette.background,
          appBar: AppBar(
            title: const Text('المركز التجاري'),
            bottom: const TabBar(
              tabs: [
                Tab(icon: Icon(Icons.face_retouching_natural), text: 'إطار الرأس'),
                Tab(icon: Icon(Icons.badge_outlined), text: 'آيدي'),
              ],
            ),
          ),
          body: StreamBuilder<Map<String, dynamic>?>(
            stream: _profile,
            builder: (context, snapshot) {
              final profile = snapshot.data;
              return TabBarView(
                children: [
                  _section(_frame(context, snapshot)),
                  _section(_ids(profile)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _section(Widget child) => SafeArea(
    top: false,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: child,
          ),
        ),
      ],
    ),
  );

  Widget _frame(
    BuildContext context,
    AsyncSnapshot<Map<String, dynamic>?> snapshot,
  ) {
    if (snapshot.hasError) {
      return const ListTile(title: Text('تعذّر تحميل إطار الرأس.'));
    }
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const LinearProgressIndicator();
    }
    final profile = snapshot.data;
    final level = VipService.levelOf(profile);
    final portrait = RoomMemberAvatar(url: profile?['photoUrl'] as String?);
    return SizedBox(
      width: double.infinity,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              if (level > 0) ...[
                VipAvatarFrame(level: level, size: 112, portrait: portrait),
                const SizedBox(height: 8),
                Text('VIP $level', textDirection: TextDirection.ltr),
              ] else
                const Icon(Icons.face_retouching_natural, size: 54),
              const SizedBox(height: 8),
              Text(
                level > 0
                    ? (VipService.wearsFrame(profile) ? 'إطارك الحالي' : 'إطار متاح للتركيب')
                    : 'يتاح إطار الرأس عند الحصول على VIP.',
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => VipDecorationsScreen(uid: widget.uid),
                  ),
                ),
                child: Text(level > 0 ? 'إدارة الإطار' : 'عرض مستويات VIP'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ids(Map<String, dynamic>? profile) => StreamBuilder(
    stream: _alias,
    builder: (context, snapshot) {
      final currentId = profile?['memberId'];
      final memberId = currentId is String && currentId.isNotEmpty
          ? currentId
          : widget.memberId;
      final alias = snapshot.data?.data()?['displayId'];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _idCard('آيدي الحساب', memberId, empty: 'الآيدي غير متاح حاليًا.'),
          const SizedBox(height: 8),
          if (snapshot.hasError)
            const ListTile(title: Text('تعذّر تحميل الآيدي المميز.'))
          else if (snapshot.connectionState == ConnectionState.waiting)
            const LinearProgressIndicator()
          else
            _idCard(
              'الآيدي المميز',
              alias is String ? alias : '',
              empty: 'ما عندك آيدي مميز حاليًا.',
            ),
        ],
      );
    },
  );

  Widget _idCard(String label, String value, {required String empty}) => Card(
    child: ListTile(
      leading: const Icon(Icons.badge_outlined),
      title: Text(label),
      subtitle: Text(
        value.isEmpty ? empty : value,
        textDirection: value.isNotEmpty && RegExp(r'^[a-zA-Z0-9]+$').hasMatch(value)
            ? TextDirection.ltr
            : TextDirection.rtl,
        textAlign: TextAlign.right,
      ),
      trailing: value.isEmpty
          ? null
          : IconButton(
              tooltip: 'نسخ الآيدي',
              icon: const Icon(Icons.copy_outlined),
              onPressed: () => _copyId(value),
            ),
    ),
  );
}
