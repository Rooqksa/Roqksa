// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/friends_service.dart';
import '../services/room_photo.dart';

const _badgeIcons = <String, String>{
  '🎵': 'موسيقى',
  '🎨': 'فن وتصميم',
  '🎙️': 'تحدّث',
  '⭐': 'نجمة',
  '🏅': 'ميدالية',
  '👑': 'تاج',
  '💎': 'ألماسة',
  '🎭': 'مسرح',
};

CollectionReference<Map<String, dynamic>> _badges(String uid) =>
    FirebaseFirestore.instance
        .collection('profileBadges')
        .doc(uid)
        .collection('awards');

class ProfileBadges extends StatefulWidget {
  const ProfileBadges({
    super.key,
    required this.uid,
    this.showEmpty = false,
    this.action,
  });

  final String uid;
  final bool showEmpty;
  final Widget? action;

  @override
  State<ProfileBadges> createState() => _ProfileBadgesState();
}

class _ProfileBadgesState extends State<ProfileBadges> {
  late final _awards = _badges(widget.uid)
      .orderBy('awardedAt', descending: true)
      .snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _awards,
    builder: (context, snapshot) {
      final awards = snapshot.data?.docs;
      if (!widget.showEmpty && (awards == null || awards.isEmpty)) {
        return const SizedBox.shrink();
      }
      return Card(
        margin: const EdgeInsets.only(top: 12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'الشارات والألقاب',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (snapshot.hasError)
                const Text('تعذر عرض الشارات الآن.')
              else if (awards == null)
                const LinearProgressIndicator()
              else if (awards.isEmpty)
                const Text('لا توجد شارات موهوبة بعد.')
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final award in awards) _BadgeLabel(data: award.data()),
                  ],
                ),
              if (widget.action != null)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: widget.action,
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _BadgeLabel extends StatelessWidget {
  const _BadgeLabel({required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final customIcon = data['iconBytes'];
    final icon = data['icon'] as String? ?? '⭐';
    return Chip(
      avatar: customIcon is Blob
          ? ClipOval(
              child: Image.memory(
                customIcon.bytes,
                width: 24,
                height: 24,
                fit: BoxFit.contain,
                errorBuilder: (_, error, stackTrace) => const Text('⭐'),
              ),
            )
          : Center(child: Text(icon)),
      label: Text(data['title'] as String, softWrap: true),
    );
  }
}

class OwnerBadgeButton extends StatefulWidget {
  const OwnerBadgeButton({
    super.key,
    required this.viewer,
    this.recipientUid,
    this.recipientName,
  });

  final User viewer;
  final String? recipientUid;
  final String? recipientName;

  @override
  State<OwnerBadgeButton> createState() => _OwnerBadgeButtonState();
}

class _OwnerBadgeButtonState extends State<OwnerBadgeButton> {
  late final _permissions = widget.viewer.getIdTokenResult();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _permissions,
    builder: (context, snapshot) {
      if (snapshot.data?.claims?['roqksaOwner'] != true) {
        return const SizedBox.shrink();
      }
      return OutlinedButton.icon(
        icon: const Icon(Icons.workspace_premium_outlined, size: 18),
        label: const Text('وهب شارة'),
        onPressed: () async {
          final granted = await showModalBottomSheet<bool>(
            context: context,
            isScrollControlled: true,
            showDragHandle: true,
            useSafeArea: true,
            builder: (_) => _BadgeGrantForm(
              recipientUid: widget.recipientUid,
              recipientName: widget.recipientName,
            ),
          );
          if (granted == true && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('تم وهب الشارة وإضافتها إلى ملف العضو.'),
              ),
            );
          }
        },
      );
    },
  );
}

class _BadgeGrantForm extends StatefulWidget {
  const _BadgeGrantForm({this.recipientUid, this.recipientName});

  final String? recipientUid;
  final String? recipientName;

  @override
  State<_BadgeGrantForm> createState() => _BadgeGrantFormState();
}

class _BadgeGrantFormState extends State<_BadgeGrantForm> {
  final _memberId = TextEditingController();
  final _title = TextEditingController();
  late String? _recipientUid = widget.recipientUid;
  late String? _recipientName = widget.recipientName;
  String _icon = '🎵';
  Uint8List? _iconBytes;
  bool _lookingUp = false;
  bool _choosingImage = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _memberId.dispose();
    _title.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    if (_lookingUp) return;
    final id = _memberId.text.trim();
    if (id.isEmpty) {
      setState(() => _error = 'أدخل معرّف العضو أولًا.');
      return;
    }
    setState(() {
      _lookingUp = true;
      _error = null;
    });
    try {
      final profile = await FriendsService().findByMemberId(id);
      if (!mounted) return;
      setState(() {
        _recipientUid = profile['uid'] as String;
        _recipientName = profile['displayName'] as String? ?? id;
      });
    } catch (_) {
      if (mounted)
        setState(() => _error = 'تعذر العثور على العضو. تحقق من المعرّف.');
    } finally {
      if (mounted) setState(() => _lookingUp = false);
    }
  }

  Future<void> _pickImage() async {
    setState(() {
      _choosingImage = true;
      _error = null;
    });
    try {
      final bytes = await pickRoomPhoto();
      if (mounted && bytes != null) setState(() => _iconBytes = bytes);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذر فتح صورة الشعار.');
    } finally {
      if (mounted) setState(() => _choosingImage = false);
    }
  }

  Future<void> _grant() async {
    final uid = _recipientUid;
    final title = _title.text.trim();
    final image = _iconBytes;
    if (uid == null || _saving || _choosingImage) return;
    if (title.isEmpty) {
      setState(() => _error = 'اكتب اسم الشارة.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _badges(uid).doc().set({
        'title': title,
        if (image == null) 'icon': _icon else 'iconBytes': Blob(image),
        'awardedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'تعذر وهب الشارة. تحقق من الاتصال وصلاحية المالك.',
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('وهب شارة', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            if (_recipientUid == null) ...[
              TextField(
                controller: _memberId,
                enabled: !_lookingUp,
                maxLength: 24,
                decoration: const InputDecoration(labelText: 'معرّف العضو'),
                onSubmitted: (_) => _lookup(),
              ),
              OutlinedButton(
                onPressed: _lookingUp ? null : _lookup,
                child: Text(_lookingUp ? 'جارٍ البحث' : 'ابحث عن العضو'),
              ),
            ] else
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(_recipientName ?? 'عضو روقكسا'),
                subtitle: const Text('مستلم الشارة'),
                trailing: widget.recipientUid != null
                    ? null
                    : TextButton(
                        onPressed: _saving
                            ? null
                            : () => setState(() {
                                _recipientUid = null;
                                _recipientName = null;
                                _error = null;
                              }),
                        child: const Text('تغيير'),
                      ),
              ),
            TextField(
              controller: _title,
              enabled: !_saving,
              maxLength: 40,
              decoration: const InputDecoration(
                labelText: 'اسم الشارة',
                hintText: 'مثال: مصمم، فنان، متحدث، شخصية مشهورة',
              ),
            ),
            const Text('شعار الشارة'),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                for (final entry in _badgeIcons.entries)
                  Tooltip(
                    message: entry.value,
                    child: ChoiceChip(
                      label: Text(entry.key, semanticsLabel: entry.value),
                      selected: _iconBytes == null && _icon == entry.key,
                      onSelected: _saving || _choosingImage
                          ? null
                          : (_) => setState(() {
                              _icon = entry.key;
                              _iconBytes = null;
                            }),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              icon: _iconBytes == null
                  ? const Icon(Icons.add_photo_alternate_outlined)
                  : Image.memory(_iconBytes!, width: 24, height: 24),
              onPressed: _saving || _choosingImage ? null : _pickImage,
              label: Text(
                _iconBytes == null
                    ? 'رفع شعار من الصور'
                    : 'تغيير الشعار المرفوع',
              ),
            ),
            if (_error case final String error)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _recipientUid == null || _saving || _choosingImage
                  ? null
                  : _grant,
              child: Text(_saving ? 'جارٍ وهب الشارة' : 'وهب الشارة'),
            ),
          ],
        ),
      ),
    ),
  );
}
