// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'royal_convoy_admin_screen.dart';

import '../services/app_staff_service.dart';
import '../services/app_safety_service.dart';
import '../services/friends_service.dart';
import '../services/vip_service.dart';
import '../widgets/profile_badges.dart';
import '../widgets/owner_mic_wave_control.dart';
import '../widgets/premium_id_catalog.dart';
import '../widgets/premium_id_color.dart';
import 'coin_agency_screen.dart';
import 'coin_top_up_screen.dart';
import 'room_observation_screen.dart';
import 'safety_reports_screen.dart';
import 'user_chat_audit_screen.dart';

class AdminPermissionsScreen extends StatefulWidget {
  const AdminPermissionsScreen({super.key});

  @override
  State<AdminPermissionsScreen> createState() => _AdminPermissionsScreenState();
}

class _AdminPermissionsScreenState extends State<AdminPermissionsScreen> {
  static const _pendingOptions = [
    'إضافة كونز يدويًا ضمن حد يحدده المالك',
    'خصم كونز يدويًا ضمن حد يحدده المالك',
    'عرض سجل الشحن والهدايا',
  ];

  final _service = const AppStaffService();
  final _memberId = TextEditingController();
  final _title = TextEditingController();
  final _scopeId = TextEditingController();
  final _premiumId = TextEditingController();
  String _premiumIdStyle = 'ember';
  late final _actor = FirebaseAuth.instance.currentUser;
  late final _token = _actor?.getIdTokenResult();
  late final _myRole = _service.watchRole(_actor!.uid);
  late final _staff = _service.watchStaff();
  late final _audit = _service.watchAudit();
  Map<String, dynamic>? _member;
  int _limit = 0;
  bool _restricted = false;
  bool _vipEnabled = false;
  final _roomPermissions = <StaffPermission>{};
  bool _busy = false;
  String? _feedback;

  @override
  void dispose() {
    _memberId.dispose();
    _title.dispose();
    _scopeId.dispose();
    _premiumId.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _feedback = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        _feedback = error is StateError
            ? error.message
            : 'تعذّر إكمال الإجراء. تحقّق من الصلاحية والاتصال ثم حاول مرة أخرى.';
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _findMember({required bool owner}) => _run(() async {
    _member = null;
    final member = await FriendsService().findByMemberId(_memberId.text);
    if (!mounted) return;
    _member = member;
    _title.clear();
    _scopeId.clear();
    _premiumId.clear();
    _premiumIdStyle = 'ember';
    _limit = 0;
    _restricted = false;
    _vipEnabled = false;
    _roomPermissions.clear();
    if (owner) {
      final role = await _service.watchRole(member['uid'] as String).first;
      if (!mounted || role == null || !role.active) return;
      _title.text = role.title;
      _limit = role.vipLimit;
      _vipEnabled = role.vipLimit > 0;
      _roomPermissions.addAll(role.roomPermissions);
      _restricted = role.vipTarget != null;
      if (role.vipTarget case final String uid) {
        final target = await FriendsService().loadPublicProfile(uid);
        if (mounted) _scopeId.text =
            (target?['memberId'] ?? '').toString();
      }
    }
  });

  Future<void> _saveRole({required bool active}) => _run(() async {
    final uid = _member?['uid'] as String?;
    final title = _title.text.trim();
    if (uid == null || uid == _actor?.uid) {
      throw StateError('اختر حسابًا آخر من نتائج البحث.');
    }
    if (title.isEmpty) throw StateError('اكتب اسم الرتبة.');
    final vipLimit = active && _vipEnabled ? _limit : 0;
    final scoped = vipLimit > 0 && _restricted;
    final target = scoped ? await FriendsService().findByMemberId(_scopeId.text) : null;
    if (target != null && (target['uid'] == uid || target['uid'] == _actor?.uid)) {
      throw StateError('اختر عضوًا غير المالك والمشرف.');
    }
    await _service.saveRole(AppStaffRole(
      uid: uid,
      title: title,
      active: active,
      vipLimit: vipLimit,
      roomPermissions: _roomPermissions,
      vipTarget: target?['uid'] as String?,
    ));
    if (mounted) _feedback = active ? 'تم حفظ الرتبة والصلاحية.' : 'تم إلغاء التفويض.';
  });

  Future<void> _savePremiumId({required bool revoke}) => _run(() async {
    final uid = _member!['uid'] as String;
    if (revoke) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('سحب الآيدي المميز؟'),
          content: const Text('سيعود العضو إلى رقمه الأساسي.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('سحب')),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      await FriendsService().revokePremiumId(uid);
      if (mounted) _feedback = 'تم سحب الآيدي المميز.';
      return;
    }
    final alias = _premiumId.text.trim();
    if (alias.isEmpty) throw StateError('اكتب الآيدي المميز أولًا.');
    final saved = await FriendsService().grantPremiumId(uid, alias, style: _premiumIdStyle);
    if (mounted) _feedback = 'تم منح الآيدي $saved.';
  });

  Future<void> _raiseVip(AppStaffRole role) => _run(() async {
    final uid = _member?['uid'] as String?;
    if (uid == null || !role.canRaiseVipFor(uid) || _limit == 0) {
      throw StateError('اختر عضوًا ومستوى ضمن صلاحيتك.');
    }
    await _service.raiseVip(uid, _limit);
    if (mounted) {
      _member = {..._member!, 'vipLevel': _limit};
      _limit = 0;
      _feedback = 'تم رفع مستوى VIP وتسجيل الإجراء.';
    }
  });

  Widget _vipLevel({required int maximum, int minimum = 0, required String label}) =>
      DropdownButtonFormField<int>(
        key: ValueKey((maximum, minimum, _limit)),
        initialValue: _limit >= minimum && _limit <= maximum ? _limit : null,
        decoration: InputDecoration(labelText: label),
        items: [
          for (var level = minimum; level <= maximum; level++)
            DropdownMenuItem(value: level, child: Text(level == 0 ? 'بدون صلاحية VIP' : 'VIP $level')),
        ],
        onChanged: _busy ? null : (value) => setState(() => _limit = value ?? 0),
      );

  Widget _memberSearch({required bool owner}) => Row(
    children: [
      Expanded(child: TextField(
        controller: _memberId,
        maxLength: 24,
        decoration: const InputDecoration(labelText: 'الرقم التعريفي للعضو', counterText: ''),
        onSubmitted: (_) => _findMember(owner: owner),
      )),
      const SizedBox(width: 8),
      FilledButton(onPressed: _busy ? null : () => _findMember(owner: owner), child: const Text('بحث')),
    ],
  );

  Widget _ownerControls() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ListTile(
        leading: const Icon(Icons.fort_outlined),
        title: const Text('قافلة المملكة'),
        onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (_) => const RoyalConvoyAdminScreen(),
        )),
      ),

      _reportQueue(),
      _observeRooms(owner: true),
      ListTile(
        leading: const Icon(Icons.manage_search),
        title: const Text('فحص رسائل مستخدم'),
        subtitle: const Text('البحث بالمعرّف وعرض المحادثات والأطراف'),
        onTap: _openMessageAudit,
      ),
      const ExpansionTile(
        title: Text('متجر الآيديات المميزة'),
        subtitle: Text('عرض الآيديات وتحديد أسعارها بالكونز'),
        children: [PremiumIdCatalog(owner: true)],
      ),
      StreamBuilder<List<AppStaffRole>>(
        stream: _staff,
        builder: (context, snapshot) => ExpansionTile(
          title: const Text('طاقم الإدارة'),
          children: [
            if (snapshot.hasError) const ListTile(title: Text('تعذّر تحميل الطاقم.')),
            if (snapshot.data?.isEmpty == true) const ListTile(title: Text('ما تم تعيين أي مشرف.')),
            for (final role in snapshot.data ?? const <AppStaffRole>[])
              FutureBuilder<Map<String, dynamic>?>(
                future: FriendsService().loadPublicProfile(role.uid),
                builder: (context, profile) => ListTile(
                  title: Text(role.title),
                  subtitle: Text((profile.data?['displayName'] ?? role.uid).toString()),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: _busy || profile.data?['memberId'] == null ? null : () {
                    _memberId.text = profile.data!['memberId'].toString();
                    _findMember(owner: true);
                  },
                ),
              ),
          ],
        ),
      ),
      _memberSearch(owner: true),
      if (_member case final member?) ...[
        const SizedBox(height: 12),
        Text((member['displayName'] ?? 'عضو همس الخليج').toString()),
        ListTile(
          leading: const Icon(Icons.account_balance_wallet_outlined),
          title: const Text('وكالة شحن العضو'),
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => CoinAgencyAdminScreen(
              initialUid: member['uid'] as String,
              initialName: member['displayName']?.toString(),
            )),
          ),
        ),
        OwnerMicWaveControl(
          key: ValueKey(('mic-wave', member['uid'])),
          uid: member['uid'] as String,
        ),
        if (member['memberId'] case final String id)
          TextButton.icon(
            onPressed: () => _openMessageAudit(initialId: id),
            icon: const Icon(Icons.manage_search),
            label: const Text('فحص رسائل العضو'),
          ),
        if (member['uid'] != _actor?.uid) _banControl(member['uid'] as String),
        OwnerBadgeButton(
          key: ValueKey(member['uid']),
          viewer: _actor!,
          recipientUid: member['uid'] as String,
          recipientName: member['displayName'] as String?,
        ),
        TextButton(
          onPressed: _busy ? null : () => _revokeBadge(member['uid'] as String),
          child: const Text('سحب شارة'),
        ),
        TextField(
          controller: _title,
          maxLength: 32,
          decoration: const InputDecoration(labelText: 'اسم الرتبة', hintText: 'مثال نائب أو دعم فني'),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('صلاحيات المشرف'),
        ),
        for (final permission in StaffPermission.values)
          CheckboxListTile(
            title: Text(permission.label),
            value: _roomPermissions.contains(permission),
            onChanged: _busy ? null : (enabled) => setState(() {
              if (enabled == true) {
                _roomPermissions.add(permission);
              } else {
                _roomPermissions.remove(permission);
              }
            }),
          ),
        CheckboxListTile(
          title: const Text('رفع VIP'),
          value: _vipEnabled,
          onChanged: _busy ? null : (enabled) => setState(() {
            _vipEnabled = enabled == true;
            if (_vipEnabled && _limit == 0) _limit = 1;
          }),
        ),
        if (_vipEnabled) ...[
          _vipLevel(minimum: 1, maximum: 17, label: 'أعلى مستوى VIP يقدر المشرف يمنحه'),
          SwitchListTile(
            title: const Text('السماح برفع VIP لعضو محدد فقط'),
            value: _restricted,
            onChanged: _busy ? null : (value) => setState(() => _restricted = value),
          ),
          if (_restricted)
            TextField(
              controller: _scopeId,
              maxLength: 24,
              decoration: const InputDecoration(labelText: 'الرقم التعريفي للعضو المسموح'),
            ),
        ],
        ExpansionTile(
          title: const Text('خيارات تحتاج تفعيل'),
          children: [
            for (final option in _pendingOptions)
              CheckboxListTile(title: Text(option), value: false, onChanged: null),
          ],
        ),
        FilledButton(onPressed: _busy ? null : () => _saveRole(active: true), child: const Text('حفظ التفويض')),
        TextButton(onPressed: _busy ? null : () => _saveRole(active: false), child: const Text('إلغاء التفويض')),
        ExpansionTile(
          title: const Text('الآيدي المميز للعضو'),
          children: [
            OwnerPremiumIdColor(
              key: ValueKey(member['uid']),
              uid: member['uid'] as String,
            ),
            TextField(
              controller: _premiumId,
              maxLength: 24,
              decoration: const InputDecoration(labelText: 'الآيدي المميز'),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.palette_outlined),
              label: Text(premiumIdColorName(_premiumIdStyle)),
              onPressed: _busy ? null : () async {
                final id = _premiumId.text.trim();
                final style = await choosePremiumIdColor(
                  context, id: id.isEmpty ? '2222282' : id, current: _premiumIdStyle,
                );
                if (mounted && style != null) {
                  setState(() => _premiumIdStyle = style);
                }
              },
            ),
            Wrap(
              spacing: 8,
              children: [
                FilledButton(onPressed: _busy ? null : () => _savePremiumId(revoke: false), child: const Text('منح الآيدي')),
                TextButton(onPressed: _busy ? null : () => _savePremiumId(revoke: true), child: const Text('سحب الآيدي')),
              ],
            ),
          ],
        ),
      ],
      const Divider(),
      _auditPanel(),
    ],
  );

  Widget _auditPanel() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _audit,
        builder: (context, snapshot) => ExpansionTile(
          title: const Text('سجل الإجراءات الإدارية'),
          children: [
            if (snapshot.hasError) const ListTile(title: Text('تعذّر تحميل سجل الإجراءات.')),
            if (snapshot.data?.docs.isEmpty == true) const ListTile(title: Text('السجل فارغ.')),
            for (final entry in snapshot.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])
              _AuditEntry(entry.data()),
          ],
        ),
      );

  Future<void> _revokeBadge(String uid) async {
    final awards = FirebaseFirestore.instance.collection('profileBadges')
        .doc(uid).collection('awards');
    final confirmed = await showDialog<DocumentReference<Map<String, dynamic>>>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('اختر الشارة التي تريد سحبها'),
        content: SizedBox(
          width: 320,
          height: 260,
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: awards.orderBy('awardedAt', descending: true).limit(50).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Text('تعذّر تحميل الشارات.');
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final docs = snapshot.data!.docs;
              if (docs.isEmpty) return const Text('لا توجد شارات لهذا العضو.');
              return ListView.builder(
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  final badge = docs[index];
                  return ListTile(
                    title: Text(badge.data()['title'] as String? ?? 'شارة'),
                    trailing: const Icon(Icons.remove_circle_outline),
                    onTap: () => Navigator.pop(dialog, badge.reference),
                  );
                },
              );
            },
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('إلغاء'))],
      ),
    );
    if (!mounted || confirmed == null) return;
    await _run(() async {
      await confirmed.delete();
      if (mounted) _feedback = 'تم سحب الشارة.';
    });
  }

  Widget _staffControls(AppStaffRole role) {
    final uid = _member?['uid'] as String?;
    final current = VipService.levelOf(_member);
    final allowed = uid != null && role.canRaiseVipFor(uid) && current < role.vipLimit;
    final grantBadge = role.roomPermissions.contains(StaffPermission.grantBadge);
    final revokeBadge = role.roomPermissions.contains(StaffPermission.revokeBadge);
    final canManageBadges = uid != null && uid != role.uid && uid != role.ownerUid;
    final approveTopUp = role.roomPermissions.contains(StaffPermission.approveTopUp);
    final rejectTopUp = role.roomPermissions.contains(StaffPermission.rejectTopUp);
    final manageBans = role.roomPermissions.contains(StaffPermission.manageAccountBans);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(role.title, style: Theme.of(context).textTheme.headlineSmall),
        if (role.roomPermissions.contains(StaffPermission.reviewReports)) _reportQueue(),
        if (role.roomPermissions.contains(StaffPermission.observePublicRooms)) _observeRooms(owner: false),
        for (final permission in role.roomPermissions)
          ListTile(leading: const Icon(Icons.check), title: Text(permission.label)),
        if (role.vipLimit > 0)
          Text('رفع VIP إلى مستوى ${role.vipLimit} كحد أقصى'),
        if (role.vipLimit > 0 || grantBadge || revokeBadge || manageBans)
          _memberSearch(owner: false),
        if (_member != null) ...[
          const SizedBox(height: 12),
          Text('${_member?['displayName'] ?? 'عضو همس الخليج'} · VIP $current'),
          if (manageBans && uid != null && uid != role.uid && uid != role.ownerUid) _banControl(uid),
          if (role.vipLimit > 0)
            if (allowed) ...[
              _vipLevel(maximum: role.vipLimit, minimum: current + 1, label: 'المستوى الجديد'),
              FilledButton(
                onPressed: _busy || _limit <= current || _limit > role.vipLimit ? null : () => _raiseVip(role),
                child: const Text('رفع مستوى VIP'),
              ),
            ] else const Text('رفع VIP لهذا الحساب خارج صلاحيتك أو أنه وصل إلى الحد المسموح.'),
          if (grantBadge && canManageBadges)
            OwnerBadgeButton(
              key: ValueKey(uid),
              viewer: _actor!,
              recipientUid: uid,
              recipientName: _member?['displayName'] as String?,
              delegated: true,
            ),
          if (revokeBadge && uid != null && canManageBadges)
            TextButton(
              onPressed: _busy ? null : () => _revokeBadge(uid),
              child: const Text('سحب شارة'),
            ),
        ],
        if (approveTopUp || rejectTopUp)
          ListTile(
            title: const Text('طلبات شحن الكونزات'),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
              builder: (_) => CoinTopUpScreen(
                staffReview: true,
                canApprove: approveTopUp,
                canReject: rejectTopUp,
              ),
            )),
          ),
        if (role.roomPermissions.contains(StaffPermission.viewAudit)) _auditPanel(),
      ],
    );
  }

  Widget _reportQueue() => ListTile(
    leading: const Icon(Icons.flag_outlined),
    title: const Text('مراجعة البلاغات'),
    onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const SafetyReportsScreen())),
  );

  Widget _observeRooms({required bool owner}) => ListTile(
    leading: const Icon(Icons.visibility_outlined),
    title: const Text('مراقبة الرومات العامة'),
    onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => RoomObservationScreen(owner: owner))),
  );

  void _openMessageAudit({String? initialId}) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => UserChatAuditScreen(
        initialUserId: initialId,
        buildBanControl: (uid) => uid == _actor?.uid
            ? const SizedBox.shrink()
            : _banControl(uid),
      ),
    ),
  );

  Widget _banControl(String uid) => _AccountBanControl(
    key: ValueKey(uid), uid: uid, busy: _busy, onChange: (banned) => _changeBan(uid, banned),
  );

  Future<void> _changeBan(String uid, bool banned) async {
    final reason = await showDialog<String>(context: context, builder: (_) => _BanDialog(banned: banned));
    if (!mounted || reason == null) return;
    await _run(() async {
      const safety = AppSafetyService();
      if (banned) {
        await safety.unbanAccount(uid);
      } else {
        await safety.banAccount(uid, reason);
      }
      if (mounted) _feedback = banned ? 'تم رفع حظر الحساب.' : 'تم حظر الحساب.';
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('طاقم الإدارة والصلاحيات')),
    body: FutureBuilder<IdTokenResult>(
      future: _token,
      builder: (context, token) {
        if (_actor == null || token.hasError) return const Center(child: Text('سجّل الدخول بحساب إداري.'));
        if (!token.hasData) return const Center(child: CircularProgressIndicator());
        if (token.data?.claims?['roqksaOwner'] == true) return _body(_ownerControls());
        return StreamBuilder<AppStaffRole?>(
          stream: _myRole,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final role = snapshot.data;
            if (role == null || !role.active) return const Center(child: Text('لا توجد صلاحية إدارية لهذا الحساب.'));
            return _body(_staffControls(role));
          },
        );
      },
    ),
  );

  Widget _body(Widget child) => Directionality(
    textDirection: TextDirection.rtl,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        child,
        if (_busy) const LinearProgressIndicator(),
        if (_feedback case final String message)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(message)),
      ],
    ),
  );
}

class _AuditEntry extends StatelessWidget {
  const _AuditEntry(this.data);
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final time = (data['createdAt'] as Timestamp?)?.toDate().toLocal();
    final label = switch (data['action']) {
      'saveStaffRole' => 'حفظ رتبة ${data['title']}',
      'revokeStaffRole' => 'إلغاء تفويض ${data['title']}',
      'raiseStaffVip' => 'رفع VIP من ${data['previousLevel']} إلى ${data['level']}',
      'giftCoinsMember' => 'إهداء ${data['coins']} كونز لعضو',
      'giftCoinsAll' => 'إهداء ${data['coins']} كونز لكل عضو · وصل إلى ${data['delivered']}',
      'reviewMemberConversations' => 'فحص قائمة محادثات عضو',
      'reviewMemberMessages' => 'فحص رسائل محادثة',
      'grantPremiumId' => 'منح آيدي مميز',
      'revokePremiumId' => 'سحب آيدي مميز',
      _ => 'إجراء إداري',
    };
    final localizations = MaterialLocalizations.of(context);
    final date = time == null ? '' :
        '\n${localizations.formatShortDate(time)} ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(time))}';
    return ListTile(
      title: Text(label),
      subtitle: Text(data['action'] == 'giftCoinsAll'
          ? 'بواسطة ${data['actorUid']}$date'
          : 'بواسطة ${data['actorUid']}\nالحساب ${data['targetUid']}$date'),
    );
  }
}

class _AccountBanControl extends StatefulWidget {
  const _AccountBanControl({super.key, required this.uid, required this.busy, required this.onChange});

  final String uid;
  final bool busy;
  final ValueChanged<bool> onChange;

  @override
  State<_AccountBanControl> createState() => _AccountBanControlState();
}

class _AccountBanControlState extends State<_AccountBanControl> {
  late final _ban = const AppSafetyService().accountBan(widget.uid).snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
    stream: _ban,
    builder: (context, snapshot) {
      final ban = snapshot.data;
      if (snapshot.hasError) return const ListTile(title: Text('تعذّر تحميل حالة الحظر.'));
      if (ban == null) return const SizedBox.shrink();
      return ListTile(
        leading: const Icon(Icons.block),
        title: Text(ban.exists ? 'رفع حظر الحساب' : 'حظر الحساب من التطبيق'),
        subtitle: ban.exists ? Text(ban.data()?['reason'] as String? ?? '') : null,
        onTap: widget.busy ? null : () => widget.onChange(ban.exists),
      );
    },
  );
}

class _BanDialog extends StatefulWidget {
  const _BanDialog({required this.banned});

  final bool banned;

  @override
  State<_BanDialog> createState() => _BanDialogState();
}

class _BanDialogState extends State<_BanDialog> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.banned ? 'رفع حظر الحساب؟' : 'حظر الحساب؟'),
    content: widget.banned ? const Text('سيتمكن العضو من استخدام همس الخليج مجددًا.') : Form(
      key: _form,
      child: TextFormField(
        controller: _reason, maxLength: 300,
        decoration: const InputDecoration(labelText: 'السبب الذي سيظهر للعضو'),
        validator: (value) => (value ?? '').trim().length < 3 ? 'اكتب سبب الحظر.' : null,
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('إلغاء')),
      FilledButton(
        onPressed: () {
          if (widget.banned || _form.currentState!.validate()) Navigator.of(context).pop(_reason.text.trim());
        },
        child: Text(widget.banned ? 'رفع الحظر' : 'تأكيد الحظر'),
      ),
    ],
  );
}
