// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/friends_service.dart';
import '../services/room_photo.dart';
import 'profile_reference_panel.dart';
import 'royal_public_profile.dart';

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
    this.reference = false,
    this.compact = false,
    this.pearlRail = false,
    this.action,
  });

  final String uid;
  final bool showEmpty;
  final bool reference;
  final bool compact;
  final bool pearlRail;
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
      if (widget.pearlRail) {
        return Column(
          children: [
            for (final award in (awards ?? []).take(3))
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                margin: const EdgeInsets.only(top: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4EBF7),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: const Color(0xFFDCC8E4)),
                ),
                child: _BadgeLabel(data: award.data(), compact: true),
              ),
          ],
        );
      }
      if (!widget.showEmpty && (awards == null || awards.isEmpty)) {
        return const SizedBox.shrink();
      }
      if (widget.compact) {
        return RoyalProfileCollectionCard(
          title: 'الشارات والألقاب',
          icon: Icons.military_tech_outlined,
          onOpen: (awards?.isNotEmpty ?? false) || widget.action != null
              ? () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => Directionality(
                    textDirection: TextDirection.rtl,
                    child: SafeArea(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.sizeOf(context).height * .72,
                        ),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(12),
                          child: ProfileBadges(
                            uid: widget.uid,
                            showEmpty: true,
                            reference: true,
                            action: widget.action,
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              : null,
          child: snapshot.hasError
              ? const Text('تعذر عرض الشارات', textAlign: TextAlign.center)
              : awards == null
              ? const LinearProgressIndicator()
              : awards.isEmpty
              ? const Text('لا توجد شارات بعد', textAlign: TextAlign.center)
              : Row(
                  children: [
                    for (final award in awards.take(3))
                      Expanded(
                        child: _BadgeLabel(data: award.data(), compact: true),
                      ),
                  ],
                ),
        );
      }
      if (widget.reference) {
        return ProfileReferencePanel(
          title: 'الشارات والألقاب',
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    children: [
                      if (snapshot.hasError)
                        const Text('تعذر عرض الشارات الآن.')
                      else if (awards == null)
                        const LinearProgressIndicator()
                      else if (awards.isEmpty) ...[
                        Opacity(
                          opacity: .55,
                          child: Image.asset(
                            'assets/profile/oud-emblem.webp',
                            height: 66,
                            excludeFromSemantics: true,
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'لا توجد شارات موهوبة بعد.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12),
                        ),
                      ] else
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final award in awards)
                              _BadgeLabel(data: award.data(), reference: true),
                          ],
                        ),
                    ],
                  ),
                ),
                if (widget.action != null)
                  Expanded(flex: 2, child: Center(child: widget.action)),
              ],
            ),
          ),
        );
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
  const _BadgeLabel({
    required this.data,
    this.reference = false,
    this.compact = false,
  });

  final Map<String, dynamic> data;
  final bool reference;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final customIcon = data['iconBytes'];
    final icon = data['icon'] as String? ?? '⭐';
    if (compact) {
      return Semantics(
        label: data['title'] as String,
        child: ExcludeSemantics(
          child: customIcon is Blob
              ? Image.memory(
                  customIcon.bytes,
                  height: 32,
                  width: 32,
                  fit: BoxFit.contain,
                  errorBuilder: (_, error, stackTrace) =>
                      Text(icon, textAlign: TextAlign.center),
                )
              : Text(
                  icon,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 24),
                ),
        ),
      );
    }
    if (reference) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (customIcon is Blob)
            Image.memory(
              customIcon.bytes,
              width: 78,
              height: 68,
              fit: BoxFit.contain,
              errorBuilder: (_, error, stackTrace) =>
                  Text(icon, style: const TextStyle(fontSize: 36)),
            )
          else
            Text(icon, style: const TextStyle(fontSize: 36)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFF35150D),
              border: Border.all(color: ProfileReferencePanel.gold),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              data['title'] as String,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: ProfileReferencePanel.gold,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      );
    }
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
    this.reference = false,
    this.delegated = false,
  });

  final User viewer;
  final bool reference;
  final bool delegated;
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
      if (!widget.delegated && snapshot.data?.claims?['roqksaOwner'] != true) {
        return const SizedBox.shrink();
      }
      Future<void> grant() async {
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
      }

      if (widget.reference) {
        return OutlinedButton(
          onPressed: grant,
          style: OutlinedButton.styleFrom(
            foregroundColor: ProfileReferencePanel.gold,
            backgroundColor: const Color(0xFF5B1022),
            side: const BorderSide(color: ProfileReferencePanel.gold),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
          ),
          child: const Text('وهب شارة', textAlign: TextAlign.center),
        );
      }
      return OutlinedButton.icon(
        icon: const Icon(Icons.workspace_premium_outlined, size: 18),
        label: const Text('وهب شارة'),
        onPressed: grant,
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
                title: Text(_recipientName ?? 'عضو همس الخليج'),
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
