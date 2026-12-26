import '../widgets/gold_chat_frames.dart';
import '../widgets/page_colors.dart';
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import '../widgets/official_rank_art.dart';
import '../widgets/vip_pencil.dart';
import 'vip_level_perks_admin_screen.dart';
import 'vip_charging_admin_screen.dart';
import 'official_vip_admin_screen.dart';
import 'vip_screen.dart';

import '../services/coin_store_service.dart';
import '../services/vip_charging_service.dart';
import '../services/vip_level_perks.dart';
import '../services/vip_service.dart';
import '../services/voice_wave_catalog.dart';
import '../widgets/vip_avatar_frame.dart';
import '../widgets/vip_chat_style.dart';
import '../widgets/voice_wave_art.dart';
import 'coin_store_screen.dart';
import 'coin_top_up_screen.dart';
import 'vip_support_screen.dart';

const _background = Color(0xFF101116);
const _panel = Color(0xFF1C2330);
const _gold = Color(0xFFF2CD8A);
const _edge = Color(0xFF9B8055);
const _subtle = Color(0xFFBDC2CE);
const _text = TextStyle(fontFamily: 'Tajawal', color: _gold, height: 1.08);
const _vip = VipService();
const _charging = VipChargingService();
const _roomMessage = 'أهلًا بكم في مجلس VIP الملكي';

Image _art(String name, {BoxFit fit = BoxFit.fill}) => Image.asset(
      'assets/royal-vip/$name.webp',
      fit: fit,
      excludeFromSemantics: true,
    );

class OfficialVipScreen extends StatefulWidget {
  const OfficialVipScreen({super.key, required this.uid})
      : _profileStream = null,
        _perkStream = null,
        _modeStream = null;

  @visibleForTesting
  const OfficialVipScreen.withStreams({
    super.key,
    required this.uid,
    required Stream<Map<String, dynamic>?> profile,
    required Stream<Map<int, VipPerkPlan>> perks,
    required Stream<CoinPurchaseMode> purchaseMode,
  })  : _profileStream = profile,
        _perkStream = perks,
        _modeStream = purchaseMode;

  final String uid;
  final Stream<Map<String, dynamic>?>? _profileStream;
  final Stream<Map<int, VipPerkPlan>>? _perkStream;
  final Stream<CoinPurchaseMode>? _modeStream;

  @override
  State<OfficialVipScreen> createState() => _OfficialVipScreenState();
}

class _OfficialVipScreenState extends State<OfficialVipScreen> {
  late final _profile = widget._profileStream ?? _vip.watchProfile(widget.uid);
  late final _config = _charging.watchConfig();
  late final _total = _charging.watchTotal(widget.uid);
  late final _mode = widget._modeStream ?? const CoinPurchaseSettings().watch();
  // Keep one listener across level changes so support and preview share the
  // latest catalog snapshot, even when they show the same level.
  late final _perkCatalog =
      widget._perkStream ?? const VipLevelPerks().watchAll();
  int? _selectedLevel;

  void _open(String pageId, Widget page) =>
      Navigator.of(context).push<void>(ThemedPageRoute(page: pageId, builder: (_) => page));

  static const _rulesText='تظهر رتبتك الحالية في البطاقة. يحدد المالك المستوى الرسمي، ويُحتسب التقدم من الشحن المعتمد عند تفعيل الشحن المدفوع. قسم التأثيرات للمعاينة.';
  void _rules(BuildContext source) {
    final copy=VipCopy.of(source);
    showModalBottomSheet<void>(context:context,builder:(sheet)=>Directionality(
      textDirection:TextDirection.rtl,child:SafeArea(child:SingleChildScrollView(
        padding:const EdgeInsets.all(20),child:Column(mainAxisSize:MainAxisSize.min,children:[
          Text(copy?.labels['rules']??_rulesText),
          if(copy?.edit!=null) TextButton.icon(onPressed:(){
            Navigator.pop(sheet);
            copy!.edit!('rules',_rulesText);
          },icon:const Icon(Icons.edit),label:const Text('تعديل القواعد')),
        ])))));
  }














  void _charge() => _open('CoinStoreScreen', CoinStoreScreen(walletUid: widget.uid));

  @override
  Widget build(BuildContext context) => VipPencils(testing:widget._profileStream!=null,child:Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: _background,
          body: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  children: [
                    _RoyalHeader(onBack: () => Navigator.maybePop(context)),
                    Expanded(
                      child: StreamBuilder<Map<String, dynamic>?>(
                        stream: _profile,
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return const Center(
                              child: Text(
                                'تعذّر تحميل مستوى VIP.',
                                style: TextStyle(color: _subtle),
                              ),
                            );
                          }
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                              child: CircularProgressIndicator(color: _gold),
                            );
                          }
                          final level = VipService.levelOf(snapshot.data);
                          final previewLevel =
                              _selectedLevel ?? (level == 0 ? 1 : level);
                          return StreamBuilder<Map<int, VipPerkPlan>>(
                            stream: _perkCatalog,
                            builder: (context, catalog) {
                              final currentPlan = catalog.data?[level];
                              return ListView(
                                padding:
                                    const EdgeInsets.fromLTRB(18, 0, 18, 12),
                                children: [
                          Wrap(
                            alignment:WrapAlignment.spaceBetween,

                                    children: [
                                      TextButton.icon(
                                        onPressed: ()=>_rules(context),
                                        style: TextButton.styleFrom(
                                          foregroundColor: _gold,
                                        ),
                                        icon: const Icon(
                                          Icons.description_outlined,
                                          size: 17,
                                        ),
label:const VipLabel('ruleButton','قواعد VIP'),
                                      ),
                                      if (currentPlan?.active == true &&
                                          currentPlan!.enabled
                                              .contains(VipPerk.vipSupport))
                                        TextButton(
                                          onPressed: () =>
                                              _open('VipSupportScreen', const VipSupportScreen()),
                                          style: TextButton.styleFrom(
                                              foregroundColor: _gold),
child:const VipLabel('support','دعم VIP'),
                                        ),
                                    ],
                                  ),
                                  _RoyalLevelCard(
                                    level: level,
                                    onCharge: _charge,
                                    progress: _progress(
                                      VipService.chargedLevelOf(snapshot.data),
                                    ),
                                  ),
                                  const SizedBox(height: 13),
                                  _SectionHeading(
                                    title: 'امتيازات VIP $previewLevel',
                              field:'l${previewLevel}_heading',
                                    menu: PopupMenuButton<int>(
                                      initialValue: previewLevel,
                                      tooltip: 'اختر المستوى للمعاينة',
                                      color: _panel,
                                      iconColor: _gold,
                                      icon: const Icon(Icons.expand_more,
                                          size: 17),
                                      style: IconButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                        minimumSize: const Size(44, 44),
                                      ),
                                      onSelected: (level) => setState(
                                          () => _selectedLevel = level),
                                      itemBuilder: (_) => [
                                        for (var i = 1;
                                            i <= VipService.officialLevelCount;
                                            i++)
                                          PopupMenuItem(
                                            value: i,
                                      child:Text(VipCopy.read(context,'l${i}_name','VIP $i'),style:_text),
                                          ),
                                      ],
                                    ),
                                  ),
                          TickerMode(enabled: widget._profileStream == null, child: RankPreview(previewLevel,frame:catalog.data?[previewLevel]?.style(VipPerk.royalFrame),bubble:VipService.bubbleCatalogLevel(catalog.data?[previewLevel]?.style(VipPerk.chatBubble)))),
                          if(VipCopy.owner(context))
                            _LevelTools(level:previewLevel),
                                  if (catalog.hasError)
                                    const Text('تعذّر تحميل المزايا.',
                                        style: TextStyle(color: _subtle))
                                  else if (!catalog.hasData)
                                    const LinearProgressIndicator(color: _gold)
                                  else
                                    TickerMode(enabled: widget._profileStream == null, child: _RoyalPrivileges(
                                      level: previewLevel,
                                      plan: catalog.data![previewLevel] ??
                                          VipPerkPlan.defaultsFor(previewLevel),
                                    )),
                                  GoldChatFramePicker(uid: widget.uid, vipLevel: level),
                                ],
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          bottomNavigationBar: _RoyalFooter(
            onCharge: _charge,
            onHistory: () => _open('CoinTopUpScreen', CoinTopUpScreen(uid: widget.uid)),
          ),
        ),
  ));

  Widget _progress(int earnedLevel) => StreamBuilder<CoinPurchaseMode>(
        stream: _mode,
        builder: (context, mode) {
          if (mode.data != CoinPurchaseMode.paid) {
            return const _GrowthBar(detail: 'التقدّم بالشحن المدفوع متوقف');
          }
          return StreamBuilder<VipChargingConfig?>(
            stream: _config,
            builder: (context, config) => StreamBuilder<int>(
              stream: _total,
              builder: (context, total) {
                final thresholds = config.data?.thresholds;
                final points = total.data;
                if (config.hasError || total.hasError) {
                  return const _GrowthBar(detail: 'تعذّر تحميل تقدم الشحن.');
                }
                if (thresholds == null ||
                    thresholds.isEmpty ||
                    points == null) {
                  return const _GrowthBar(detail: 'إعداد التقدّم بالشحن');
                }
                final top = earnedLevel >= thresholds.length;
                final target = top ? thresholds.last : thresholds[earnedLevel];
                return _GrowthBar(
                  points: points,
                  target: target,
                  nextLevel: top ? null : earnedLevel + 1,
                  value: top || target <= 0
                      ? 1
                      : (points / target).clamp(0, 1).toDouble(),
                  detail: top
                      ? 'اكتمل تقدّم الشحن'
                      : '${_group((target - points).clamp(0, target))} نقطة للوصول إلى VIP ${earnedLevel + 1}',
                );
              },
            ),
          );
        },
      );
}

String _group(int n) => n.toString().replaceAllMapped(
      RegExp(r'\d(?=(?:\d{3})+$)'),
      (match) => '${match[0]},',
    );

class _RoyalHeader extends StatelessWidget {
  const _RoyalHeader({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: 36,
        child: Stack(
          alignment: Alignment.center,
          children: [
          if(VipCopy.of(context)?.labels.containsKey('title')==true)
            SizedBox(width:170,child:FittedBox(fit:BoxFit.scaleDown,child:Text(VipCopy.read(context,'title','مستوى VIP الملكي'),style:_text.copyWith(fontSize:18))))
          else
              Semantics(
header:true,
              label: 'مستوى VIP الملكي',
              child: SizedBox(
                width: 161,
                child: _art('title', fit: BoxFit.contain),
              ),
            ),
          PositionedDirectional(end:12,child:VipPen('title','مستوى VIP الملكي')),
            PositionedDirectional(
              start: 9,
              child: IconButton(
                tooltip: 'رجوع',
                onPressed: onBack,
                color: _gold,
                icon: const Icon(Icons.chevron_right,
                    size: 26, textDirection: TextDirection.ltr),
              ),
            ),
          ],
        ),
      );
}

class _RoyalLevelCard extends StatelessWidget {
  const _RoyalLevelCard({
    required this.level,
    required this.onCharge,
    required this.progress,
  });

  final int level;
  final VoidCallback onCharge;
  final Widget progress;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          return Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                  child: _art(level == 10 ? 'hero' : 'hero-custom')),
              if (level != 10)
                Positioned.fill(
                  child: FractionallySizedBox(
                    alignment: const Alignment(-.725, .213),
                    widthFactor: .104,
                    heightFactor: .154,
                    child: ExcludeSemantics(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          level > 0 ? '$level' : '—',
                          style: _text.copyWith(
                            fontSize: width * .074,
                            fontWeight: FontWeight.w900,
                            height: 1,
                            shadows: const [
                              Shadow(
                                color: Color(0xFF090A12),
                                blurRadius: 4,
                                offset: Offset(1, 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: width * 397 / 968),
                child: Padding(
                  padding:
                      EdgeInsets.fromLTRB(width * .335, 16, width * .05, 13),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
VipLabel(level>0?'current':'inactive',
                        level > 0
? 'المستوى الحالي'
: 'VIP غير مفعّل',suffix:level>0?' VIP $level':'',
                        textAlign: TextAlign.left,
                        style: _text.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      progress,
                      const SizedBox(height: 7),
                      Align(
                        alignment: Alignment.centerRight,
                        child: _RoyalButton(
                          onPressed: onCharge,
                          label: 'شحن فوري',
                          icon: Icons.diamond_outlined,
                          compact: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      );
}

class _GrowthBar extends StatelessWidget {
  const _GrowthBar({
    required this.detail,
    this.value = 0,
    this.nextLevel,
    this.points,
    this.target,
  });

  final String detail;
  final double value;
  final int? nextLevel;
  final int? points;
  final int? target;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (points != null && target != null)
VipLabel('points','نقاط النمو',
suffix:' ${_group(points!)} / ${_group(target!)}',
              textAlign: TextAlign.left,
              style: const TextStyle(color: _subtle, fontSize: 11, height: 1.1),
            ),
          const SizedBox(height: 5),
VipLabel('growth',
            'شريط النمو',
            textAlign: TextAlign.left,
            style: _text.copyWith(fontSize: 11, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Row(
            textDirection: TextDirection.ltr,
            children: [
              Expanded(
                child: Semantics(
                  label: 'شريط النمو',
                  value: '${(value * 100).round()}٪',
                  child: Container(
                    height: 9,
                    padding: const EdgeInsets.all(1.2),
                    decoration: BoxDecoration(
                      color: const Color(0xFF282525),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _edge),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: value,
                        heightFactor: 1,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.all(Radius.circular(12)),
                            gradient: LinearGradient(
                              colors: [Color(0xFF96602C), Color(0xFFFFE5A1)],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (nextLevel != null) ...[
                const SizedBox(width: 5),
VipLabel('l${nextLevel}_name',
                  'VIP $nextLevel',
                  style:
                      _text.copyWith(fontSize: 11, fontWeight: FontWeight.w800),
                ),
              ],
            ],
          ),
          const SizedBox(height: 3),
if(nextLevel!=null)
  VipLabel('remaining','باقي',suffix:' $detail',style:const TextStyle(color:_subtle,fontSize:10.5))
else if(detail=='اكتمل تقدّم الشحن'||detail=='التقدّم بالشحن المدفوع متوقف'||detail=='إعداد التقدّم بالشحن')
  VipLabel(detail=='اكتمل تقدّم الشحن'?'complete':detail=='إعداد التقدّم بالشحن'?'setup':'paused',detail,style:const TextStyle(color:_subtle,fontSize:10.5))
else Text(
            detail,
            textAlign: TextAlign.left,
            style: const TextStyle(color: _subtle, fontSize: 10.5, height: 1.1),
          ),
        ],
      );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.field,this.menu});
  final String field;

  final String title;
  final Widget? menu;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          if (menu != null) menu!,
          Flexible(
            flex: 4,
child: VipLabel(field,
              title,
              style: _text.copyWith(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 9),
          const Expanded(
            flex: 3,
            child: SizedBox(
              height: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                    colors: [_edge, Color(0xFF1B1816)],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
}

class _RoyalPrivileges extends StatelessWidget {
  const _RoyalPrivileges({required this.level, required this.plan});

  final int level;
  final VipPerkPlan plan;

  @override
  Widget build(BuildContext context) {
    final perks = plan.enabled;
    if (perks.isEmpty && !VipCopy.owner(context)) {
return VipLabel('l${level}_empty',
        'لم تُحدّد مزايا لهذا المستوى بعد.',
        style: TextStyle(color: _subtle),
      );
    }
    final effects = perks.intersection({
      VipPerk.royalFrame,
      VipPerk.soundWave,
      VipPerk.chatBubble,
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GridView.count(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 3,
          mainAxisSpacing: 7,
          crossAxisSpacing: 7,
          childAspectRatio: 307 / 195,
          children: [
            for (final perk in VipPerk.values)
              _RoyalTile(
                perk: perk,
                level: level,
                enabled: perks.contains(perk),
                styleId: plan.style(perk),
              ),
          ],
        ),
        if (effects.isNotEmpty) ...[
          const SizedBox(height: 16),
_SectionHeading(field:'l${level}_preview',title:'معاينة التأثيرات في الغرفة'),
          const SizedBox(height: 8),
          _RoomEffects(level: level, effects: effects, plan: plan),
        ],
        if (plan.giftWaves.isNotEmpty)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.card_giftcard, color: _gold),
title:VipLabel('l${level}_waveGift',
              plan.giftWaves.map(VoiceWaveListing.labelFor).join(' • '),
              style: _text,
            ),
subtitle:VipLabel('l${level}_giftInfo',
              'هدية دائمة مرة واحدة عند الحصول على المستوى',
              style: TextStyle(color: _subtle),
            ),
          ),
        if (plan.style(VipPerk.entranceEffect) case final effect?)
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: VipEntranceEffect(
              style: effect,
child:VipLabel('l${level}_arrival','معاينة الدخول إلى الغرفة'),
            ),
          ),
      ],
    );
  }
}

class _RoyalTile extends StatelessWidget {
  final int? styleId;
  const _RoyalTile({
    required this.styleId,
    required this.perk,
    required this.level,
    required this.enabled,
  });

  final VipPerk perk;
  final int level;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final asset = switch (perk) {
      VipPerk.soundWave => 'wave',
      VipPerk.royalFrame => 'frame',
      VipPerk.rankBadge => level == 10 ? 'badge-10' : 'badge-custom',
      VipPerk.specialId => 'id',
      VipPerk.entranceEffect => 'entrance',
      VipPerk.chatBubble => 'bubble',
      VipPerk.vipSupport => 'support',
      VipPerk.roomImmunity => 'shield',
      VipPerk.giftBox => 'chest',
    };
    final original = perk == VipPerk.rankBadge ? 'شعار VIP $level' : perk.label;
    final keyName='l${level}_${perk.name}';
    final label=VipCopy.read(context,keyName,original);
    final custom=VipCopy.of(context)?.labels.containsKey(keyName)==true;
    return Stack(fit:StackFit.expand,children:[Semantics(
      label: enabled ? label : '$label، غير متاح لهذا المستوى',
      child: ExcludeSemantics(
        child: Opacity(
          opacity: enabled ? 1 : .42,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (perk == VipPerk.rankBadge || perk == VipPerk.royalFrame || perk == VipPerk.chatBubble)
                Padding(padding: const EdgeInsets.fromLTRB(7, 3, 7, 24),
                  child: perk == VipPerk.royalFrame
                    ? FittedBox(child: RankPortrait(styleId??level, 62))
                    : RankArt(perk==VipPerk.chatBubble?(VipService.bubbleCatalogLevel(styleId)??level):level, perk == VipPerk.rankBadge ? RankPart.badge : RankPart.bubble))
              else _art(asset),
if(custom || perk == VipPerk.chatBubble || perk == VipPerk.royalFrame || (perk == VipPerk.rankBadge && level == 10)) Align(alignment:Alignment.bottomCenter,child:Container(
  width:double.infinity,height:24,color:const Color(0xFF191522),alignment:Alignment.center,
  child:FittedBox(fit:BoxFit.scaleDown,child:Text(label,style:_text.copyWith(fontSize:12)))))
else if (perk == VipPerk.rankBadge && level != 10)
                Align(
                  alignment: const Alignment(0, .61),
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
        ),
),
),PositionedDirectional(top:2,end:2,child:VipPen(keyName,original,
    tooltip:'تعديل $original • VIP $level',
    action:(){
      if(!VipCopy.owner(context))return;
      Navigator.of(context).push<void>(MaterialPageRoute<void>(builder:(_)=>
        VipLevelPerksAdminScreen(initialLevel:level,focusPerk:perk,
          rename:()=>VipCopy.of(context)?.edit?.call(keyName,original))));
    }))]);
  }
}

class _RoomEffects extends StatefulWidget {
  const _RoomEffects({
    required this.level,
    required this.effects,
    required this.plan,
  });

  final int level;
  final Set<VipPerk> effects;
  final VipPerkPlan plan;

  @override
  State<_RoomEffects> createState() => _RoomEffectsState();
}

class _RoomEffectsState extends State<_RoomEffects>
    with SingleTickerProviderStateMixin {
  late final _palette = _vip.watchColors();
  late final _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateWave();
  }

  @override
  void didUpdateWidget(covariant _RoomEffects oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateWave();
  }

  void _updateWave() {
    final animated = widget.effects.contains(VipPerk.soundWave) &&
        widget.plan.style(VipPerk.soundWave) == null &&
        !MediaQuery.disableAnimationsOf(context);
    if (animated && !_wave.isAnimating) {
      _wave.repeat(reverse: true);
    } else if (!animated && _wave.isAnimating) {
      _wave.stop();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final frame = widget.effects.contains(VipPerk.royalFrame);
    final wave = widget.effects.contains(VipPerk.soundWave);
    final bubble = widget.effects.contains(VipPerk.chatBubble);

    final waveId = widget.plan.style(VipPerk.soundWave);
    final bubbleStyle = widget.plan.style(VipPerk.chatBubble);
    final bubbleLevel = VipService.bubbleCatalogLevel(bubbleStyle);
    const mic = CircleAvatar(
      radius: 24,
      backgroundColor: _background,
      child: Icon(Icons.mic, color: _gold, size: 23),
    );
    final hasSeat = frame || wave;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0xFF343B4A)),
        gradient: const LinearGradient(
          colors: [Color(0xFF1D2431), Color(0xFF171C27)],
        ),
      ),
      child: Row(
        children: [
          if (bubble)
            Expanded(
              flex: 6,
              child: bubbleStyle == null
                  ? _RoyalMessage(level: widget.level)
                  : bubbleLevel == null
                      ? VipChatBubble(
                          level: widget.level,
                          color: Color(0xFF000000 | bubbleStyle),
                          text: VipCopy.read(context,'l${widget.level}_sample',_roomMessage),
                        )
                      : StreamBuilder<List<int>>(
                          stream: _palette,
                          builder: (context, snapshot) => VipChatBubble.catalog(
                            level: bubbleLevel,
                            palette: snapshot.data ?? VipService.defaultColors,
                            text: VipCopy.read(context,'l${widget.level}_sample',_roomMessage),
                          ),
                        ),
            ),
if(bubble && VipCopy.owner(context))VipPen('l${widget.level}_sample',_roomMessage),
          if (bubble && hasSeat)
const SizedBox(
              height: 62,
              child: VerticalDivider(width: 16, color: Color(0xFF38404E)),
            ),
          if (hasSeat)
            Expanded(
              flex: 5,
              child: Column(
                children: [
                    SizedBox(
                      height: 69,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (wave && waveId != null)
                            VoiceWaveArt(
                              id: waveId,
                              size: 70,
                              animate: !MediaQuery.disableAnimationsOf(context),
                            )
                          else if (wave)
                            AnimatedBuilder(
                              animation: _wave,
                              builder: (context, child) => Container(
                                width: 54 + 15 * _wave.value,
                                height: 54 + 15 * _wave.value,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: _gold.withValues(
                                        alpha: .55 - .32 * _wave.value),
                                  ),
                                ),
                              ),
                            ),
                          if (frame)
                            VipAvatarFrame(
                              level: widget.plan.style(VipPerk.royalFrame)??widget.level,
                              size: 58,
                              portrait: mic,
                            )
                          else
                            mic,
                        ],
                      ),
                    ),
VipLabel('l${widget.level}_seat',
                    'مقعد المتحدث (VIP ${widget.level})',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: _subtle, fontSize: 10.5, height: 1.1),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _RoyalMessage extends StatelessWidget {
  const _RoyalMessage({required this.level});

  final int level;

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 486 / 138,
        child: LayoutBuilder(
          builder: (context, constraints) => Stack(
            fit: StackFit.expand,
            children: [
              _art('message'),
              Positioned(
                right: constraints.maxWidth * .084,
                top: constraints.maxHeight * .134,
                child: Text(
VipCopy.read(context,'l${level}_speaker','VIP $level | الملك'),
                  style: _text.copyWith(
                    fontSize: constraints.maxWidth * .046,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Positioned(
                left: 8,
                right: 8,
                bottom: constraints.maxHeight * .23,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
VipCopy.read(context,'l${level}_sample',_roomMessage),
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ),
if(VipCopy.owner(context))PositionedDirectional(start:0,top:0,child:VipPen('l${level}_speaker','VIP $level | الملك')),
],
          ),
        ),
      );
}

class _RoyalFooter extends StatelessWidget {
  const _RoyalFooter({required this.onCharge, required this.onHistory});

  final VoidCallback onCharge;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          color: _panel,
          border: Border(top: BorderSide(color: Color(0xFF3A4050))),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(18, 9, 18, 9),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 524),
              child: Row(
                children: [
                  Expanded(
                    flex: 27,
                    child: _RoyalButton(
                      onPressed: onHistory,
                      label: 'سجل الشحن',
                      outline: true,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    flex: 73,
                    child: _RoyalButton(
                      onPressed: onCharge,
                      label: 'ترقية وشحن VIP',
                      icon: Icons.diamond_outlined,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _RoyalButton extends StatelessWidget {
  const _RoyalButton({
    required this.onPressed,
    required this.label,
    this.icon,
    this.outline = false,
    this.compact = false,
  });

  final VoidCallback onPressed;
  final String label;
  final IconData? icon;
  final bool outline;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = outline ? _gold : const Color(0xFF302311);
    final radius = BorderRadius.circular(8);
    final id=compact?'instant':outline?'history':'upgrade';
    return Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            color: outline ? const Color(0xFF272625) : null,
            borderRadius: radius,
            border: Border.all(
              color: outline ? _edge : const Color(0xFFFFE7AF),
              width: 1.2,
            ),
            gradient: outline
                ? null
                : const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFFFFE6A9),
                      Color(0xFFDAB46D),
                      Color(0xFFAC7840),
                    ],
                  ),
            boxShadow: outline
                ? null
                : const [BoxShadow(color: Color(0x85E7B96A), blurRadius: 7)],
          ),
          child: TextButton(
            onPressed: onPressed,
            style: TextButton.styleFrom(
              foregroundColor: color,
              shape: RoundedRectangleBorder(borderRadius: radius),
              minimumSize: Size(0, compact ? 29 : 43),
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 8 : 5,
                vertical: 3,
              ),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: compact ? 14 : 18),
                  const SizedBox(width: 5),
                ],
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
VipCopy.read(context,id,label),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: compact ? 12 : 14,
                        height: 1.05,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
VipPen(id,label),
              ],
            ),
          ),
        ));
  }
}

class _LevelTools extends StatefulWidget{
  const _LevelTools({required this.level});
  final int level;
  @override
  State<_LevelTools> createState()=>_LevelToolsState();
}
class _LevelToolsState extends State<_LevelTools>{
  late final config=_charging.watchConfig();
  void open(Widget page)=>Navigator.of(context).push<void>(MaterialPageRoute<void>(builder:(_)=>page));
  @override
  Widget build(BuildContext context){
    final level=widget.level;
    return Card(color:_panel,child:Padding(padding:const EdgeInsets.all(10),child:Column(
      crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        VipLabel('l${level}_name','VIP $level',style:_text.copyWith(fontSize:16)),
        ExpansionTile(
          title:const Text('تعديل نصوص VIP',style:_text),
          leading:const Icon(Icons.edit,color:_gold,size:17),
          children:[
            for(final perk in VipPerk.values)
              ListTile(title:VipLabel('l${level}_${perk.name}',
                perk==VipPerk.rankBadge?'شعار VIP $level':perk.label,style:_text)),
            ListTile(title:VipLabel('l${level}_sample',_roomMessage,style:_text)),
            ListTile(title:VipLabel('l${level}_speaker','VIP $level | الملك',style:_text)),
            const ListTile(title:VipLabel('support','دعم VIP',style:_text)),
            const ListTile(title:VipLabel('points','نقاط النمو',style:_text)),
            const ListTile(title:VipLabel('remaining','باقي',style:_text)),
            const ListTile(title:VipLabel('complete','اكتمل تقدّم الشحن',style:_text)),
          ],
        ),
        if(level<=VipChargingConfig.levelCount)
          StreamBuilder<VipChargingConfig?>(stream:config,builder:(_,snapshot){
            final amount=snapshot.data?.thresholds[level-1];
            return Row(children:[
              Expanded(child:Text('نقاط الترقية • ${amount==null?'غير محددة':_group(amount)}',style:_text)),
              VipPen('','نقاط الترقية',action:()=>open(VipChargingAdminScreen(initialLevel:level))),
            ]);
          }),
        Wrap(spacing:8,children:[
          TextButton.icon(onPressed:()=>open(VipLevelPerksAdminScreen(initialLevel:level)),
            icon:const Icon(Icons.edit,size:16),label:const Text('المزايا والأشكال')),
          TextButton.icon(onPressed:()=>open(const OfficialVipAdminScreen()),
            icon:const Icon(Icons.edit,size:16),label:const Text('الدخوليات والمستويات')),
          TextButton.icon(onPressed:()=>open(const VipAdminScreen()),
            icon:const Icon(Icons.edit,size:16),label:const Text('الألوان والشارات')),
        ]),
      ])));
  }
}
