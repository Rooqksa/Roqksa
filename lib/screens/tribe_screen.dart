// ignore_for_file: deprecated_member_use

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/friends_service.dart';
import '../services/tribe_service.dart';
import '../services/tribe_army_service.dart';
import '../widgets/tribe_controls.dart';
import '../widgets/tribe_army_panel.dart';
import '../widgets/tribe_shield_design.dart';

class TribeScreen extends StatefulWidget {
  const TribeScreen({super.key, required this.id});

  final String id;

  @override
  State<TribeScreen> createState() => _TribeScreenState();
}

class _TribeScreenState extends State<TribeScreen> {
  final _service = const TribeService();
  late final _setup = const TribeArmyService().watch(widget.id);
  late Future<TribeDetails> _details = _service.details(widget.id);
  bool _saving = false;

  void _reload() {
    if (mounted) setState(() => _details = _service.details(widget.id));
  }

  Future<void> _perform(Future<void> Function() action) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await action();
      _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is StateError
                  ? error.message.toString()
                  : 'تعذر إكمال الطلب.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _leave() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('مغادرة القبيلة؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('مغادرة'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted)
      await _perform(() => _service.leave(widget.id));
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: StreamBuilder<TribeArmySetup?>(
      stream: _setup,
      builder: (context, setup) {
        return Theme(
          data: tribeShieldTheme(Theme.of(context)),
          child: _page(setup),
        );
      },
    ),
  );

  Widget _page(AsyncSnapshot<TribeArmySetup?> setup) => Scaffold(
    appBar: AppBar(title: const Text('القبيلة')),
    body: FutureBuilder<TribeDetails>(
      future: _details,
      builder: (context, snapshot) {
        final details = snapshot.data;
        if (snapshot.hasError) {
          return Center(
            child: OutlinedButton(
              onPressed: _reload,
              child: const Text('إعادة تحميل القبيلة'),
            ),
          );
        }
        if (details == null)
          return const Center(child: CircularProgressIndicator());
        final tribe = details.tribe;
        final leader =
            tribe.leaderUid == FirebaseAuth.instance.currentUser?.uid;
        final created = tribe.createdAt?.toLocal();
        final localizations = MaterialLocalizations.of(context);
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              children: [
                TribeShieldBanner(
                  name: tribe.name,
                  level: 'المستوى ${localizations.formatDecimal(tribe.level)}',
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.groups_outlined),
                    title: Text(
                      '${localizations.formatDecimal(tribe.memberUids.length)} عضو',
                    ),
                    subtitle: tribe.description.isEmpty
                        ? null
                        : Text(tribe.description),
                    trailing: created == null
                        ? null
                        : Text(localizations.formatShortDate(created)),
                  ),
                ),
                TribeArmyPanel(
                  key: ValueKey(tribe.id),
                  tribeId: tribe.id,
                  isLeader: leader,
                  tribeName: tribe.name,
                  canEnterCity: leader || details.isMember,
                  snapshot: setup,
                ),
                Card(
                  child: ExpansionTile(
                    leading: const Icon(Icons.groups_outlined),
                    title: const Text('الأعضاء'),
                    initiallyExpanded: tribe.memberUids.length <= 8,
                    children: [
                      for (final uid in tribe.memberUids)
                        _TribeMember(
                          key: ValueKey(uid),
                          uid: uid,
                          leader: uid == tribe.leaderUid,
                        ),
                    ],
                  ),
                ),
                if (leader) ...[
                  Card(
                    child: ExpansionTile(
                      leading: const Icon(Icons.person_add_outlined),
                      title: const Text('طلبات الانضمام'),
                      subtitle: Text(
                        '${localizations.formatDecimal(details.applicants.length)} طلب',
                      ),
                      children: [
                        for (final uid in details.applicants)
                          _TribeMember(
                            key: ValueKey(uid),
                            uid: uid,
                            trailing: Wrap(
                              children: [
                                IconButton(
                                  tooltip: 'قبول',
                                  onPressed: _saving
                                      ? null
                                      : () => _perform(
                                          () => _service.decide(
                                            tribe.id,
                                            uid,
                                            true,
                                          ),
                                        ),
                                  icon: const Icon(Icons.check),
                                ),
                                IconButton(
                                  tooltip: 'رفض',
                                  onPressed: _saving
                                      ? null
                                      : () => _perform(
                                          () => _service.decide(
                                            tribe.id,
                                            uid,
                                            false,
                                          ),
                                        ),
                                  icon: const Icon(Icons.close),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.settings_outlined),
                      title: const Text('إعدادات القبيلة'),
                      onTap: _saving
                          ? null
                          : () async {
                              if (await showTribeEditor(context, tribe: tribe))
                                _reload();
                            },
                    ),
                  ),
                ] else if (details.isMember)
                  OutlinedButton(
                    onPressed: _saving ? null : _leave,
                    child: const Text('مغادرة القبيلة'),
                  )
                else if (details.canJoin)
                  FilledButton(
                    onPressed: _saving || details.pending
                        ? null
                        : () => _perform(() => _service.join(tribe.id)),
                    child: Text(
                      details.pending ? 'طلبك قيد المراجعة' : 'طلب الانضمام',
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _TribeMember extends StatefulWidget {
  const _TribeMember({
    super.key,
    required this.uid,
    this.leader = false,
    this.trailing,
  });

  final String uid;
  final bool leader;
  final Widget? trailing;

  @override
  State<_TribeMember> createState() => _TribeMemberState();
}

class _TribeMemberState extends State<_TribeMember> {
  late final _profile = FriendsService().loadPublicProfile(widget.uid);

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
    future: _profile,
    builder: (context, snapshot) {
      final profile = snapshot.data;
      final name = profile?['displayName'];
      final photo = profile?['photoUrl'];
      return ListTile(
        leading: CircleAvatar(
          foregroundImage: photo is String && photo.isNotEmpty
              ? NetworkImage(photo)
              : null,
          child: const Icon(Icons.person_outline),
        ),
        title: Text(name is String && name.isNotEmpty ? name : 'عضو همس الخليج'),
        subtitle: widget.leader ? const Text('قائد القبيلة') : null,
        trailing: widget.trailing,
      );
    },
  );
}
