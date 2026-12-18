import 'package:cloud_firestore/cloud_firestore.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

const _plans = [('basic', 'منجم مبتدئ'), ('standard', 'منجم متوسط')];
const _period = Duration(days: 30);

DocumentReference<Map<String, dynamic>> get _settings =>
    FirebaseFirestore.instance.collection('appConfig').doc('mineSubscription');

CollectionReference<Map<String, dynamic>> _members(String plan) =>
    FirebaseFirestore.instance
        .collection('mineSubscriptions')
        .doc(plan)
        .collection('members');

Map<String, dynamic> _state(String state) => {
  'state': state,
  'updatedAt': FieldValue.serverTimestamp(),
};

class MineSubscriptionScreen extends StatelessWidget {
  const MineSubscriptionScreen({super.key, required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context) => _MineTabs(
    title: 'اشتراك المنجم',
    panel: (plan) => _MinePlan(key: ValueKey(plan), plan: plan, uid: uid),
  );
}

class MineSubscriptionAdminScreen extends StatelessWidget {
  const MineSubscriptionAdminScreen({super.key});

  @override
  Widget build(BuildContext context) => _MineTabs(
    title: 'إدارة اشتراك المنجم',
    panel: (plan) => _MineAdminPlan(key: ValueKey(plan), plan: plan),
  );
}

class _MineTabs extends StatelessWidget {
  const _MineTabs({required this.title, required this.panel});

  final String title;
  final Widget Function(String) panel;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: _plans.length,
    child: Scaffold(
      appBar: AppBar(
        title: Text(title),
        bottom: TabBar(
          tabs: [for (final (_, label) in _plans) Tab(text: label)],
        ),
      ),
      body: TabBarView(children: [for (final (plan, _) in _plans) panel(plan)]),
    ),
  );
}

class _MinePlan extends StatefulWidget {
  const _MinePlan({super.key, required this.plan, required this.uid});

  final String plan;
  final String uid;

  @override
  State<_MinePlan> createState() => _MinePlanState();
}

class _MinePlanState extends State<_MinePlan> {
  late final _config = _settings.snapshots();
  late final _member = _members(widget.plan).doc(widget.uid);
  late final _subscription = _member.snapshots();
  bool _busy = false;

  Future<void> _activate(bool free) async {
    setState(() => _busy = true);
    try {
      await _member.set(_state(free ? 'active' : 'pending'));
    } catch (_) {
      if (mounted) _mineError(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _config,
    builder: (context, config) => StreamBuilder(
      stream: _subscription,
      builder: (context, subscription) {
        if (config.hasError || subscription.hasError) {
          return const Center(child: Text('تعذّر تحميل اشتراك المنجم.'));
        }
        if (!config.hasData || !subscription.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final free = config.data?.data()?[widget.plan] == 'free';
        final current = subscription.data?.data();
        final date = (current?['updatedAt'] as Timestamp?)?.toDate();
        final end = date?.add(_period);
        final active =
            current?['state'] == 'active' &&
            (end?.isAfter(DateTime.now()) ?? true);
        final pending = current?['state'] == 'pending' && !free;
        final accent = widget.plan == 'basic'
            ? const Color(0xFF52CF91)
            : const Color(0xFF85AEFF);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.asset(
                'assets/tribes/royal-quarry.webp',
                height: 200,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.construction, color: accent),
                    title: Text(
                      _plans.firstWhere((entry) => entry.$1 == widget.plan).$2,
                    ),
                    subtitle: Text(
                      free ? 'تفعيل مجاني' : 'اشتراك بموافقة الإدارة',
                    ),
                  ),
                  const Divider(height: 1),
                  const ListTile(
                    leading: Icon(Icons.calendar_month_outlined),
                    title: Text('مدة الاشتراك'),
                    subtitle: Text('٣٠ يومًا من تاريخ التفعيل'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.verified_outlined),
                    title: const Text('حالة الاشتراك'),
                    subtitle: Text(
                      active && end != null
                          ? 'مفعّل حتى ${MaterialLocalizations.of(context).formatShortDate(end)}'
                          : active
                          ? 'مفعّل'
                          : pending
                          ? 'طلبك بانتظار الموافقة'
                          : 'غير مفعّل',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy || active || pending
                  ? null
                  : () => _activate(free),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: const Color(0xFF121612),
              ),
              child: Text(free ? 'تفعيل مجاني' : 'طلب اشتراك'),
            ),
          ],
        );
      },
    ),
  );
}

class _MineAdminPlan extends StatefulWidget {
  const _MineAdminPlan({super.key, required this.plan});

  final String plan;

  @override
  State<_MineAdminPlan> createState() => _MineAdminPlanState();
}

class _MineAdminPlanState extends State<_MineAdminPlan> {
  late final _config = _settings.snapshots();
  late final _requests = _members(widget.plan)
      .where('state', isEqualTo: 'pending')
      .limit(50)
      .snapshots();
  bool _saving = false;

  Future<void> _write(Future<void> Function() action) async {
    setState(() => _saving = true);
    try {
      await action();
    } catch (_) {
      if (mounted) _mineError(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      StreamBuilder(
        stream: _config,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Text('تعذّر تحميل إعداد الباقة.');
          if (!snapshot.hasData) return const LinearProgressIndicator();
          final free = snapshot.data?.data()?[widget.plan] == 'free';
          return SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('مجاني')),
              ButtonSegment(value: false, label: Text('اشتراك')),
            ],
            selected: {free},
            onSelectionChanged: _saving
                ? null
                : (values) => _write(
                    () => _settings.set({
                      widget.plan: values.single ? 'free' : 'subscription',
                    }, SetOptions(merge: true)),
                  ),
          );
        },
      ),
      const SizedBox(height: 24),
      Text('طلبات الاشتراك', style: Theme.of(context).textTheme.titleLarge),
      StreamBuilder(
        stream: _requests,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Text('تعذّر تحميل الطلبات.');
          final requests = snapshot.data?.docs;
          if (requests == null) return const LinearProgressIndicator();
          if (requests.isEmpty)
            return const ListTile(
              title: Text('لا توجد طلبات بانتظار الموافقة.'),
            );
          return Column(
            children: [
              for (final request in requests)
                ListTile(
                  title: FutureBuilder(
                    future: FirebaseFirestore.instance
                        .collection('publicProfiles')
                        .doc(request.id)
                        .get(),
                    builder: (context, profile) => Text(
                      profile.data?.data()?['displayName'] as String? ?? 'عضو',
                    ),
                  ),
                  subtitle: SelectableText(request.id),
                  trailing: Wrap(
                    children: [
                      IconButton(
                        tooltip: 'تفعيل الاشتراك',
                        onPressed: _saving
                            ? null
                            : () => _write(
                                () => request.reference.set(_state('active')),
                              ),
                        icon: const Icon(Icons.check),
                      ),
                      IconButton(
                        tooltip: 'رفض الطلب',
                        onPressed: _saving
                            ? null
                            : () => _write(request.reference.delete),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );
}

void _mineError(BuildContext context) => ScaffoldMessenger.of(context)
    .showSnackBar(
      const SnackBar(content: Text('تعذّر إتمام الطلب. حاول مرة أخرى.')),
    );
