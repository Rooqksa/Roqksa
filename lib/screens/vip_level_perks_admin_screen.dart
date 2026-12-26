// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/vip_level_perks.dart';
import '../services/vip_service.dart';
import '../services/voice_wave_catalog.dart';
import '../widgets/official_rank_art.dart';
import '../widgets/vip_chat_style.dart';
import '../widgets/voice_wave_art.dart';
import '../widgets/burgundy_theme.dart';

class VipLevelPerksAdminScreen extends StatefulWidget {
  const VipLevelPerksAdminScreen({super.key,this.initialLevel=1,this.focusPerk,this.rename});
  final int initialLevel;
  final VipPerk? focusPerk;
  final VoidCallback? rename;

  @override
  State<VipLevelPerksAdminScreen> createState() =>
      _VipLevelPerksAdminScreenState();
}

class _VipLevelPerksAdminScreenState extends State<VipLevelPerksAdminScreen> {
  static const _service = VipLevelPerks();
  final _drafts = <int, VipPerkPlan>{};
  final _streams = <int, Stream<VipPerkPlan>>{};
  late final _palette = const VipService().watchColors();
  late int _level = widget.initialLevel;
  bool _saving = false;

  Future<void> _save() async {
    final level = _level;
    final draft = _drafts[level];
    if (_saving || draft == null) return;
    setState(() => _saving = true);
    try {
      await _service.save(level, draft);
      if (!mounted) return;
      setState(() => _drafts.remove(level));
      if(widget.focusPerk!=null){Navigator.pop(context);return;}
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('تم حفظ مزايا VIP $level.')));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر حفظ المزايا. حاول مرة أخرى.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static const _colors = {
    0xEAC574: 'ذهبي',
    0x78DAFF: 'أزرق',
    0xCE9BF8: 'بنفسجي',
    0x65D6A0: 'زمردي',
    0xFF8C9D: 'وردي',
  };
  static const _entrances = {
    1: 'وميض',
    2: 'تاج',
    3: 'شارة',
    18: 'دخول الذهبي الناري',
    19: 'دخول الثلجي'
  };
  bool _available(VipPerk perk) => perk != VipPerk.roomImmunity || _level >= 10;

  Map<int, String> get _waves => {
        for (final id in VoiceWaveCollection.animatedIds)
          id: VoiceWaveListing.labelFor(id),
      };

  Map<int, String> _options(VipPerk perk) => switch (perk) {
        VipPerk.royalFrame => {
            for (var i = 1; i <= VipService.officialLevelCount; i++)
              i: 'إطار VIP $i',
          },
        VipPerk.soundWave => _waves,
        VipPerk.chatBubble => {
            for (var i = 1; i <= VipService.officialLevelCount; i++)
              VipService.bubbleCatalogStyle(i): 'فقاعة VIP $i',
          },
        VipPerk.specialId || VipPerk.rankBadge => _colors,
        VipPerk.entranceEffect => _entrances,
        _ => const {},
      };

  int _defaultStyle(VipPerk perk) => switch (perk) {
        VipPerk.royalFrame => _level,
        VipPerk.chatBubble => VipService.bubbleCatalogStyle(_level),
        _ => _options(perk).keys.first,
      };

  void _change(VipPerkPlan plan, VipPerk perk, {bool? checked, int? style}) {
    final enabled = plan.enabled.where(_available).toSet();
    final styles = {...plan.styles};
    if (checked == false) {
      enabled.remove(perk);
      styles.remove(perk);
    } else {
      enabled.add(perk);
      if (style != null) styles[perk] = style;
      if (perk == VipPerk.giftBox) styles.putIfAbsent(perk, () => 201202);
      if (_options(perk).isNotEmpty) {
        styles.putIfAbsent(perk, () => _defaultStyle(perk));
      }
    }
    for (final perk in enabled) {
      if (perk == VipPerk.giftBox) styles.putIfAbsent(perk, () => 201202);
      if (_options(perk).isNotEmpty) {
        styles.putIfAbsent(perk, () => _defaultStyle(perk));
      }
    }
    setState(
      () => _drafts[_level] = VipPerkPlan(
        active: true,
        enabled: enabled,
        styles: styles,
      ),
    );
  }

  void _activate(VipPerkPlan plan) {
    final enabled = plan.enabled.where(_available).toSet();
    setState(
      () => _drafts[_level] = VipPerkPlan(
        active: true,
        enabled: enabled,
        styles: {
          for (final perk in enabled)
            if (perk == VipPerk.giftBox)
              perk: plan.style(perk) ?? 201202
            else if (_options(perk).isNotEmpty)
              perk: plan.style(perk) ?? _defaultStyle(perk),
        },
      ),
    );
  }

  Widget _perkTile(VipPerkPlan plan, VipPerk perk) {
    final options = _options(perk);
    final value = plan.style(perk);
    final available = _available(perk);
    final bubbleLevel = perk == VipPerk.chatBubble
        ? VipService.bubbleCatalogLevel(value)
        : null;
    final gift = perk == VipPerk.giftBox && plan.enabled.contains(perk);
    final pack = value ?? 201202;
    final first = pack ~/ 1000;
    final second = pack % 1000;
    return Column(
      children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(perk == VipPerk.specialId ? 'مظهر المعرّف' : perk.label),
          subtitle: switch (perk) {
            VipPerk.roomImmunity => const Text(
                'حماية من طرد المالك ومشرفي الروم، من VIP 10',
              ),
            VipPerk.giftBox => const Text(
                'موجتان دائمتان، مرة واحدة لكل عضو في المستوى',
              ),
            _ => null,
          },
          value: available && plan.enabled.contains(perk),
          onChanged: _saving || !available
              ? null
              : (checked) => _change(plan, perk, checked: checked),
        ),
        if (gift)
          for (final index in [0, 1])
            DropdownButtonFormField<int>(
              key: ValueKey((_level, index, pack)),
              initialValue: index == 0 ? first : second,
              decoration: InputDecoration(
                labelText: 'موجة الهدية ${index + 1}',
              ),
              items: [
                for (final entry in _waves.entries)
                  if (entry.key != (index == 0 ? second : first))
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
              ],
              onChanged: _saving
                  ? null
                  : (id) {
                      if (id == null) return;
                      final updated =
                          index == 0 ? id * 1000 + second : first * 1000 + id;
                      _change(plan, perk, style: updated);
                    },
            ),
        if (options.isNotEmpty && plan.enabled.contains(perk))
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  key: ValueKey((_level, perk, value)),
                  initialValue:
                      perk == VipPerk.chatBubble || options.containsKey(value)
                          ? value
                          : null,
                  decoration: InputDecoration(
                    labelText: 'اختيار ${perk.label}',
                  ),
                  isExpanded: true,
                  items: [
                    if (perk == VipPerk.chatBubble &&
                        value != null &&
                        bubbleLevel == null)
                      DropdownMenuItem(
                          value: value, child: const Text('اللون المحفوظ')),
                    for (final option in options.entries)
                      DropdownMenuItem(
                        value: option.key,
                        child: Text(option.value),
                      ),
                  ],
                  onChanged: _saving
                      ? null
                      : (style) => _change(plan, perk, style: style),
                ),
              ),
              if (bubbleLevel != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 8),
                  child: StreamBuilder<List<int>>(
                    stream: _palette,
                    builder: (context, snapshot) => VipChatBubble.catalog(
                      level: bubbleLevel,
                      palette: snapshot.data ?? VipService.defaultColors,
                      text: 'مرحبًا',
                    ),
                  ),
                ),
              if (value != null && perk == VipPerk.royalFrame)
                RankPortrait(value, 55),
              if (value != null && perk == VipPerk.soundWave)
                VoiceWaveArt(id: value, size: 55),
            ],
          ),
      ],
    );
  }

  Widget _frameChoice(VipPerkPlan plan,int id){
    final chosen=plan.style(VipPerk.royalFrame)==id;
    return OutlinedButton(
      style:OutlinedButton.styleFrom(
        padding:const EdgeInsets.all(6),
        side:BorderSide(color:chosen?const Color(0xFFFFD478):Colors.white24,width:chosen?2:1),
      ),
      onPressed:_saving?null:()=>_change(plan,VipPerk.royalFrame,style:id),
      child:Column(mainAxisSize:MainAxisSize.min,children:[
        SizedBox.square(dimension:52,child:RankArt(id,RankPart.frame)),
        Text(chosen?'✓ $id':'$id'),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Theme(
          data: BurgundyTheme.of(context),
          child: Scaffold(
            appBar: AppBar(title: Text(widget.focusPerk==null?'مزايا مستويات VIP':'${widget.focusPerk!.label} • VIP $_level')),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if(widget.rename!=null)
                  TextButton.icon(onPressed:widget.rename,icon:const Icon(Icons.edit),label:const Text('تعديل اسم المربع')),
                if(widget.focusPerk==null) DropdownButtonFormField<int>(
                  initialValue: _level,
                  decoration: const InputDecoration(labelText: 'مستوى VIP'),
                  items: [
                    for (var level = 1;
                        level <= VipService.officialLevelCount;
                        level++)
                      DropdownMenuItem(value: level, child: Text('VIP $level')),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) {
                          if (value != null) setState(() => _level = value);
                        },
                ),
                const SizedBox(height: 12),
                const Text(
                  'تتفعّل المزايا المحفوظة تلقائيًا للأعضاء في هذا المستوى.',
                ),
                const SizedBox(height: 12),
                StreamBuilder<VipPerkPlan>(
                  key: ValueKey(_level),
                  stream: _streams.putIfAbsent(
                    _level,
                    () => _service.watch(_level),
                  ),
                  builder: (context, snapshot) {
                    if (snapshot.hasError)
                      return const Text('تعذّر تحميل مزايا المستوى.');
                    final saved = snapshot.data;
                    if (saved == null) return const LinearProgressIndicator();
                    final selected = _drafts[_level] ?? saved;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!selected.active)
                          OutlinedButton(
                            onPressed:
                                _saving ? null : () => _activate(selected),
                            child: const Text('تفعيل مزايا هذا المستوى'),
                          ),
                        for (final perk in VipPerk.values)
                          if(widget.focusPerk==null || widget.focusPerk==perk) _perkTile(selected, perk),
                        if(widget.focusPerk==VipPerk.royalFrame)
                          Wrap(alignment:WrapAlignment.center,spacing:6,runSpacing:6,children:[
                            for(var i=1;i<=VipService.officialLevelCount;i++)
                              _frameChoice(selected,i),
                          ]),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _saving || !_drafts.containsKey(_level)
                              ? null
                              : _save,
                          child: Text(_saving ? 'جارٍ الحفظ…' : 'حفظ المزايا'),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
}
