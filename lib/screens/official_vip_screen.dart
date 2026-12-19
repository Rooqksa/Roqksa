// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/coin_store_service.dart';
import '../services/vip_charging_service.dart';
import '../services/vip_service.dart';
import '../widgets/vip_avatar_frame.dart';
import '../widgets/vip_chat_style.dart';
import 'coin_store_screen.dart';
import 'coin_top_up_screen.dart';

const _background = Color(0xFF0D111A);
const _panel = Color(0xFF191F30);
const _gold = Color(0xFFF2CD8A);
const _edge = Color(0xFF746143);
const _subtle = Color(0xFFBAC2D0);
const _goldGradient = LinearGradient(colors: [_gold, Color(0xFFB78545)]);
const _vip = VipService();
const _charging = VipChargingService();

class OfficialVipScreen extends StatefulWidget {
  const OfficialVipScreen({super.key, required this.uid});

  final String uid;

  @override
  State<OfficialVipScreen> createState() => _OfficialVipScreenState();
}

class _OfficialVipScreenState extends State<OfficialVipScreen> {
  late final _profile = _vip.watchProfile(widget.uid);
  late final _config = _charging.watchConfig();
  late final _total = _charging.watchTotal(widget.uid);
  late final _mode = const CoinPurchaseSettings().watch();

  void _open(Widget page) =>
      Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));

  void _rules() => showModalBottomSheet<void>(
    context: context,
    builder: (context) => const Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'تظهر رتبتك الحالية في البطاقة. يحدد المالك المستوى الرسمي، ويُحتسب التقدم من الشحن المعتمد عند تفعيل الشحن المدفوع. قسم التأثيرات للمعاينة.',
          ),
        ),
      ),
    ),
  );

  void _charge() => _open(CoinStoreScreen(walletUid: widget.uid));

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: _gold,
        title: const Text(
          'VIP همس الخليج',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'قواعد VIP',
            onPressed: _rules,
            icon: const Icon(Icons.description_outlined),
          ),
        ],
      ),
      body: StreamBuilder<Map<String, dynamic>?>(
        stream: _profile,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text(
                'تعذّر تحميل مستوى VIP.',
                style: TextStyle(color: Colors.white),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: _gold));
          }
          final profile = snapshot.data;
          final level = VipService.levelOf(profile);
          final previewLevel = level == 0 ? 1 : level;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 9, 16, 20),
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: _edge),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF32334A),
                      Color(0xFF151A29),
                      Color(0xFF1E1924),
                    ],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              level == 0
                                  ? 'VIP غير مفعّل'
                                  : 'المستوى الحالي VIP $level',
                              style: const TextStyle(
                                color: _gold,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 7),
                            if (VipService.officialLevelOf(profile) != null)
                              const Text(
                                'مستوى رسمي · يحدده المالك',
                                style: TextStyle(color: _subtle),
                              ),
                            _progress(VipService.chargedLevelOf(profile)),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: _charge,
                              style: TextButton.styleFrom(
                                foregroundColor: _gold,
                              ),
                              icon: const Icon(
                                Icons.diamond_outlined,
                                size: 17,
                              ),
                              label: const Text('خيارات الشحن'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      _VipCrest(level: level),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 19),
              const _SectionHeading(title: 'امتيازات VIP', subtitle: 'معاينة'),
              const SizedBox(height: 9),
              _PrivilegeGrid(level: previewLevel),
              const SizedBox(height: 17),
              const _SectionHeading(title: 'معاينة التأثيرات في الغرفة'),
              const SizedBox(height: 10),
              _RoomEffects(level: previewLevel),
            ],
          );
        },
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: _panel,
          border: Border(top: BorderSide(color: _edge)),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _open(CoinTopUpScreen(uid: widget.uid)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _gold,
                    side: const BorderSide(color: _edge),
                  ),
                  child: const Text('سجل الشحن'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: _charge,
                  style: FilledButton.styleFrom(
                    backgroundColor: _gold,
                    foregroundColor: _background,
                  ),
                  icon: const Icon(Icons.diamond_outlined, size: 18),
                  label: const Text('ترقية وشحن VIP'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _progress(int earnedLevel) => StreamBuilder<CoinPurchaseMode>(
    stream: _mode,
    builder: (context, mode) {
      if (mode.data != CoinPurchaseMode.paid) {
        return const Text(
          'التقدّم بالشحن المدفوع متوقف',
          style: TextStyle(color: _subtle, fontSize: 12),
        );
      }
      return StreamBuilder<VipChargingConfig?>(
        stream: _config,
        builder: (context, config) => StreamBuilder<int>(
          stream: _total,
          builder: (context, total) {
            final thresholds = config.data?.thresholds;
            final points = total.data;
            if (config.hasError || total.hasError)
              return const Text(
                'تعذّر تحميل تقدم الشحن.',
                style: TextStyle(color: _subtle),
              );
            if (thresholds == null || points == null) {
              return const Text(
                'إعداد التقدّم بالشحن',
                style: TextStyle(color: _subtle, fontSize: 12),
              );
            }
            final top = earnedLevel >= thresholds.length;
            final next = top ? thresholds.last : thresholds[earnedLevel];
            final progress = top
                ? 1.0
                : (points / next).clamp(0.0, 1.0).toDouble();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  top
                      ? 'اكتمل تقدّم الشحن'
                      : 'شريط النمو · VIP ${earnedLevel + 1}',
                  style: const TextStyle(color: _subtle, fontSize: 12),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: LinearProgressIndicator(
                    value: progress,
                    color: _gold,
                    backgroundColor: _background,
                    minHeight: 7,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$points من $next كونز شحن معتمد',
                  style: const TextStyle(color: _subtle, fontSize: 11),
                ),
              ],
            );
          },
        ),
      );
    },
  );
}

class _VipCrest extends StatelessWidget {
  const _VipCrest({required this.level});

  final int level;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 88,
    height: 98,
    child: Stack(
      alignment: Alignment.center,
      children: [
        ShaderMask(
          shaderCallback: _goldGradient.createShader,
          child: const Icon(
            Icons.hexagon_outlined,
            size: 86,
            color: Colors.white,
          ),
        ),
        const Icon(Icons.hexagon, size: 71, color: Color(0xFF243856)),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'VIP',
              style: TextStyle(
                color: _gold,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
              ),
            ),
            Text(
              level == 0 ? '—' : '$level',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w900,
                height: 1,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(Icons.diamond_outlined, size: 14, color: _gold),
      const SizedBox(width: 7),
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            color: _gold,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      if (subtitle case final caption?)
        Text(caption, style: const TextStyle(color: _subtle, fontSize: 11)),
    ],
  );
}

class _PrivilegeGrid extends StatelessWidget {
  const _PrivilegeGrid({required this.level});

  final int level;

  @override
  Widget build(BuildContext context) => GridView.count(
    shrinkWrap: true,
    crossAxisCount: 3,
    mainAxisSpacing: 8,
    crossAxisSpacing: 8,
    childAspectRatio: 1.20,
    physics: const NeverScrollableScrollPhysics(),
    children: [
      for (final (label, icon) in [
        ('موجة الصوت', Icons.graphic_eq),
        ('إطار ملكي', Icons.account_circle_outlined),
        ('شعار VIP $level', Icons.workspace_premium_outlined),
        ('معرف خاص', Icons.badge_outlined),
        ('تأثير دخول', Icons.auto_awesome_outlined),
        ('فقاعة الدردشة', Icons.chat_bubble_outline),
        ('خدمة VIP', Icons.support_agent),
        ('حصانة الغرف', Icons.shield_outlined),
        ('صندوق هدايا', Icons.card_giftcard),
      ])
        DecoratedBox(
          decoration: BoxDecoration(
            color: _panel,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: _edge),
          ),
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: _gold, size: 23),
                const SizedBox(height: 4),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

class _RoomEffects extends StatefulWidget {
  const _RoomEffects({required this.level});

  final int level;

  @override
  State<_RoomEffects> createState() => _RoomEffectsState();
}

class _RoomEffectsState extends State<_RoomEffects>
    with SingleTickerProviderStateMixin {
  late final _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  )..repeat();

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: _panel,
      border: Border.all(color: _edge),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        Expanded(
          child: VipChatBubble(
            level: widget.level,
            color: _gold,
            text: 'أهلًا بك في مجلس همس الخليج',
          ),
        ),
        const SizedBox(width: 10),
        SizedBox.square(
          dimension: 86,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (!MediaQuery.disableAnimationsOf(context))
                AnimatedBuilder(
                  animation: _wave,
                  builder: (context, _) => Container(
                    width: 58 + 28 * _wave.value,
                    height: 58 + 28 * _wave.value,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _gold.withValues(alpha: 1 - _wave.value),
                      ),
                    ),
                  ),
                ),
              VipAvatarFrame(
                level: widget.level,
                size: 70,
                portrait: const ColoredBox(
                  color: _background,
                  child: Icon(Icons.mic, color: _gold, size: 25),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
