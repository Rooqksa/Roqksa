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

String _priceKey(String plan) => '${plan}PriceHalalas';

String _priceText(int amount) =>
    '${amount ~/ 100}.${(amount % 100).toString().padLeft(2, '0')}';

int? _parsePrice(String text) {
  const eastern = '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹';
  final normalized = text
      .trim()
      .split('')
      .map((char) {
        final digit = eastern.indexOf(char);
        return digit >= 0 ? '${digit % 10}' : char;
      })
      .join()
      .replaceAll('٫', '.')
      .replaceAll(',', '.');
  final match = RegExp(r'^([0-9]{1,6})(?:\.([0-9]{1,2}))?$')
      .firstMatch(normalized);
  if (match == null) return null;
  final whole = int.parse(match.group(1)!);
  final fraction = int.parse((match.group(2) ?? '').padRight(2, '0'));
  final amount = whole * 100 + fraction;
  return amount > 0 && amount <= 10000000 ? amount : null;
}

class MineSubscriptionScreen extends StatefulWidget {
  const MineSubscriptionScreen({super.key, required this.uid});

  final String uid;

  @override
  State<MineSubscriptionScreen> createState() => _MineSubscriptionScreenState();
}

class _MineSubscriptionScreenState extends State<MineSubscriptionScreen> {
  late final _config = _settings.snapshots();
  late final _memberships = {
    for (final (id, _) in _plans) id: _members(id).doc(widget.uid).snapshots(),
  };
  String _plan = _plans.first.$1;
  bool _busy = false;

  Future<void> _activate(bool free, int? price) async {
    final plan = _plan;
    if (_busy || (!free && price == null)) return;
    if (!free) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('تأكيد طلب اشتراك المنجم'),
          content: Text(
            'السعر الشهري ${_priceText(price!)} ر.س. يُراجع المالك طلبك قبل التفعيل.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('إرسال الطلب'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true || _busy || _plan != plan) return;
    }
    setState(() => _busy = true);
    try {
      await _members(plan).doc(widget.uid).set({
        ..._state(free ? 'active' : 'pending'),
        if (!free) 'requestedPriceHalalas': price,
      });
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
      key: ValueKey(_plan),
      stream: _memberships[_plan],
      builder: (context, membership) {
        final settings = config.data?.data();
        final free = settings?[_plan] == 'free';
        final price = settings?[_priceKey(_plan)] as int?;
        final current = membership.data?.data();
        final end = (current?['updatedAt'] as Timestamp?)?.toDate().add(
          _period,
        );
        final active =
            current?['state'] == 'active' &&
            (end?.isAfter(DateTime.now()) ?? true);
        final pending = current?['state'] == 'pending' && !free;
        final quoted = current?['requestedPriceHalalas'] as int?;
        final displayPrice = pending || active ? quoted : price;
        final freeDisplay = (pending || active) ? quoted == null && free : free;
        final ready =
            config.hasData &&
            membership.hasData &&
            !config.hasError &&
            !membership.hasError;
        final gold = _plan == 'standard';
        final accent = gold ? const Color(0xFFEBC785) : const Color(0xFFA4E3C2);
        final light = gold ? const Color(0xFFF9E9BF) : const Color(0xFFCBEEDB);
        final wash = gold ? const Color(0xFF412E1D) : const Color(0xFF163727);
        final ink = gold ? const Color(0xFF251908) : const Color(0xFF111D17);
        final status = active
            ? (end == null
                  ? 'مفعّل'
                  : 'مفعّل حتى ${MaterialLocalizations.of(context).formatShortDate(end)}')
            : pending
            ? 'بانتظار الموافقة'
            : free || price != null
            ? 'غير مفعّل'
            : 'بانتظار تحديد السعر';
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: const Color(0xFF101514),
            appBar: AppBar(
              backgroundColor: const Color(0xFF101514),
              foregroundColor: Colors.white,
              title: const Text('همس الخليج'),
            ),
            body: SafeArea(
              bottom: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                children: [
                  _MineHero(accent: accent, wash: wash),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final (id, label) in _plans) ...[
                        if (id != _plans.first.$1) const SizedBox(width: 8),
                        Expanded(child: _planButton(id, label, accent, wash)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (config.hasError || membership.hasError)
                    const Text(
                      'تعذّر تحميل اشتراك المنجم.',
                      style: TextStyle(color: Colors.white),
                    )
                  else if (!ready)
                    const LinearProgressIndicator(),
                  _MineBalance(
                    gold: gold,
                    light: light,
                    accent: accent,
                    wash: wash,
                  ),
                  const SizedBox(height: 14),
                  _MineBenefits(accent: accent),
                ],
              ),
            ),
            bottomNavigationBar: DecoratedBox(
              decoration: const BoxDecoration(
                color: Color(0xFF0D1310),
                border: Border(top: BorderSide(color: Color(0xFF2A342E))),
              ),
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      onPressed:
                          !ready ||
                              _busy ||
                              active ||
                              pending ||
                              (!free && price == null)
                          ? null
                          : () => _activate(free, price),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        foregroundColor: ink,
                        backgroundColor: accent,
                        disabledForegroundColor: light,
                        disabledBackgroundColor: wash,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              active
                                  ? 'الاشتراك مفعّل'
                                  : pending
                                  ? 'تم إرسال الطلب'
                                  : free
                                  ? 'تفعيل مجاني'
                                  : 'اشترك',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (!freeDisplay)
                            Flexible(
                              child: Text(
                                displayPrice == null
                                    ? 'السعر غير محدد'
                                    : '${_priceText(displayPrice)} ر.س. / شهر',
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      ready && (pending || active)
                          ? status
                          : 'الأرصدة والمزايا أمثلة للعرض.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFFB8C3B9),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _planButton(String id, String label, Color accent, Color wash) {
    final selected = _plan == id;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: _busy ? null : () => setState(() => _plan = id),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          foregroundColor: selected ? accent : Colors.white,
          backgroundColor: selected ? wash : const Color(0xFF181D1B),
          side: BorderSide(color: selected ? accent : const Color(0xFF3B433F)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              id == 'basic'
                  ? Icons.diamond_outlined
                  : Icons.workspace_premium_outlined,
              size: 18,
            ),
            const SizedBox(width: 5),
            Expanded(child: Text(label, textAlign: TextAlign.start)),
            if (selected) Icon(Icons.check, size: 15, color: accent),
          ],
        ),
      ),
    );
  }
}

class _MineHero extends StatelessWidget {
  const _MineHero({required this.accent, required this.wash});

  final Color accent;
  final Color wash;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 158),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      border: Border.all(color: accent.withValues(alpha: .42)),
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(24),
        bottom: Radius.circular(12),
      ),
      gradient: RadialGradient(
        center: const Alignment(-.66, .36),
        radius: 1.15,
        colors: [accent.withValues(alpha: .26), wash, const Color(0xFF101713)],
      ),
    ),
    child: Row(
      children: [
        const Expanded(
          flex: 6,
          child: Text(
            'اشتراك المنجم',
            style: TextStyle(
              color: Color(0xFFFBF6EB),
              fontSize: 28,
              height: 1.2,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Expanded(
          flex: 4,
          child: Image.asset(
            'assets/tribes/royal-quarry.webp',
            fit: BoxFit.contain,
          ),
        ),
      ],
    ),
  );
}

class _MineBalance extends StatelessWidget {
  const _MineBalance({
    required this.gold,
    required this.light,
    required this.accent,
    required this.wash,
  });

  final bool gold;
  final Color light;
  final Color accent;
  final Color wash;

  @override
  Widget build(BuildContext context) {
    final (total, instant, daily) = gold
        ? ('5,800,000', '1,900,000', '130,000')
        : ('630,000', '180,000', '15,000');
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF171E1A),
        border: Border.all(color: const Color(0xFF354139)),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [wash, const Color(0xFF171E1A)],
                begin: Alignment.centerRight,
                end: Alignment.centerLeft,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'إجمالي الرصيد الشهري',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'مثال لرصيد ٣٠ يومًا',
                          style: TextStyle(
                            color: Color(0xFFBCC9BE),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      total,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        color: light,
                        fontSize: 29,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: _MineFact(
                  icon: Icons.bolt,
                  accent: accent,
                  label: 'فور التفعيل',
                  value: instant,
                ),
              ),
              const SizedBox(
                height: 45,
                child: VerticalDivider(width: 1, color: Color(0xFF354139)),
              ),
              Expanded(
                child: _MineFact(
                  icon: Icons.calendar_today_outlined,
                  accent: accent,
                  label: 'يوميًا',
                  value: daily,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MineBenefits extends StatelessWidget {
  const _MineBenefits({required this.accent});

  final Color accent;

  static const _items = [
    (Icons.workspace_premium_outlined, 'شارة وإطار للملف'),
    (Icons.visibility_outlined, 'معرفة زوّار ملفك'),
    (Icons.videocam_outlined, 'قصص فيديو'),
    (Icons.photo_library_outlined, 'صور في المحادثة'),
    (Icons.account_circle_outlined, 'صورة رمزية متحركة'),
    (Icons.play_circle_outline, 'قائمة مشاهدي القصص'),
    (Icons.content_cut, 'صنع الملصقات'),
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'مزايا الباقة',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            'مقترحة للعرض',
            style: TextStyle(color: Color(0xFFBCC9BE), fontSize: 11),
          ),
        ],
      ),
      const SizedBox(height: 7),
      for (var i = 0; i < _items.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              Expanded(child: _tile(_items[i])),
              const SizedBox(width: 6),
              Expanded(
                child: i + 1 < _items.length
                    ? _tile(_items[i + 1])
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
    ],
  );

  Widget _tile((IconData, String) item) => Container(
    constraints: const BoxConstraints(minHeight: 39),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xFF171E1A),
      border: Border.all(color: const Color(0xFF2B3730)),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Icon(item.$1, color: accent, size: 16),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            item.$2,
            style: const TextStyle(color: Colors.white, fontSize: 11.5),
          ),
        ),
      ],
    ),
  );
}

class _MineFact extends StatelessWidget {
  const _MineFact({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color accent;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
    child: Row(
      children: [
        Icon(icon, size: 20, color: accent),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                label,
                style: const TextStyle(color: Color(0xFFBCC9BE), fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    ),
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

  Future<void> _editSettings(bool free, int? price) async {
    var selectedFree = free;
    var input = price == null ? '' : _priceText(price);
    final form = GlobalKey<FormState>();
    final settings = await showDialog<(bool, int?)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('إعداد الباقة'),
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('مجاني')),
                    ButtonSegment(value: false, label: Text('اشتراك')),
                  ],
                  selected: {selectedFree},
                  onSelectionChanged: (values) =>
                      refresh(() => selectedFree = values.single),
                ),
                if (!selectedFree) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: input,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'السعر الشهري بالريال السعودي',
                      hintText: '19.99',
                    ),
                    onChanged: (value) => input = value,
                    validator: (value) => _parsePrice(value ?? '') == null
                        ? 'أدخل سعرًا من ٠٫٠١ إلى ١٠٠٬٠٠٠ ر.س.'
                        : null,
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                if (!form.currentState!.validate()) return;
                Navigator.pop(context, (selectedFree, _parsePrice(input)));
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || settings == null) return;
    final (isFree, amount) = settings;
    await _write(
      () => _settings.set({
        widget.plan: isFree ? 'free' : 'subscription',
        if (amount != null) _priceKey(widget.plan): amount,
      }, SetOptions(merge: true)),
    );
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
          final data = snapshot.data?.data();
          final free = data?[widget.plan] == 'free';
          final price = data?[_priceKey(widget.plan)] as int?;
          return Card(
            child: ListTile(
              leading: const Icon(Icons.tune),
              title: Text(free ? 'مجاني' : 'اشتراك'),
              subtitle: Text(
                free
                    ? 'تفعيل مباشر'
                    : price == null
                    ? 'السعر غير محدد'
                    : '${_priceText(price)} ر.س. شهريًا',
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: _saving ? null : () => _editSettings(free, price),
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
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(request.id),
                      if (request.data()['requestedPriceHalalas']
                          case final int amount)
                        Text('${_priceText(amount)} ر.س. عند الطلب'),
                    ],
                  ),
                  trailing: Wrap(
                    children: [
                      IconButton(
                        tooltip: 'تفعيل الاشتراك',
                        onPressed: _saving
                            ? null
                            : () => _write(
                                () =>
                                    request.reference.update(_state('active')),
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
