// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'package:flutter/material.dart';

import '../services/voice_wave_catalog.dart';
import '../services/premium_id_store.dart';
import '../widgets/voice_wave_art.dart';
import '../widgets/premium_id_catalog.dart';
import 'mall_screen.dart';
import 'vip_screen.dart';

class MyDecorationsScreen extends StatefulWidget {
  const MyDecorationsScreen({
    super.key,
    required this.uid,
    required this.memberId,
  });

  final String uid;
  final String memberId;

  @override
  State<MyDecorationsScreen> createState() => _MyDecorationsScreenState();
}

class _MyDecorationsScreenState extends State<MyDecorationsScreen> {
  static const _catalog = VoiceWaveCatalog();
  static const _background = Color(0xFF100D14);
  static const _surface = Color(0xFF221923);
  static const _accent = Color(0xFFFFCB82);
  static const _ink = Color(0xFFFFEEE8);
  static const _muted = Color(0xFFBEB0BC);
  late final _waves = _catalog.watchOwnedWaves(widget.uid);
  late final _equipped = _catalog.watchEquipped(widget.uid);
  late final _alias = const PremiumIdStore().watchAlias(widget.uid);
  bool _busy = false;

  void _openStore() => Navigator.of(context).push<void>(
    ThemedPageRoute(page: 'MallScreen',
      builder: (_) => MallScreen(
        uid: widget.uid,
        memberId: widget.memberId,
        showVoiceWaves: true,
      ),
    ),
  );

  Future<void> _selectWave(int id, int? equipped) async {
    if (_busy || (id == 0 && equipped == null)) return;
    final active = equipped == id;
    final equip = id != 0 && !active;
    final target = id == 0 ? equipped! : id;
    final action = active ? 'إزالة' : 'استخدام';
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: _surface,
      showDragHandle: true,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: _preview(id, 96)),
                const SizedBox(height: 12),
                Text(
                  _label(id),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _ink, fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: _accent, foregroundColor: _background),
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(action),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await _catalog.equip(widget.uid, target, equipped: equip);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
          error is FormatException ? error.message : 'تعذّر تغيير الموجة. حاول مرة ثانية.',
        )));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _label(int id) => id == 0 ? 'الافتراضية' : VoiceWaveListing.labelFor(id);

  Widget _preview(int id, double size) => id == 0
      ? SizedBox.square(
          dimension: size,
          child: Icon(Icons.mic_none_rounded, size: size * .45, color: _muted),
        )
      : VoiceWaveArt(id: id, size: size);

  Widget _waveTile(int id, int? equipped) {
    final active = id == (equipped ?? 0);
    return Card(
      color: _surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: active ? _accent : const Color(0xFF3C2B36)),
      ),
      child: InkWell(
        onTap: _busy || (id == 0 && active) ? null : () => _selectWave(id, equipped),
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Column(
            children: [
              Expanded(child: Center(child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _preview(id, 82),
              ))),
              Text(_label(id), maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _ink, fontWeight: FontWeight.bold)),
              Text(active ? 'مستخدمة' : 'اضغط للاستخدام',
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(color: active ? _accent : _muted, fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ownedWaves() => StreamBuilder<List<int>>(
    stream: _waves,
    builder: (context, waves) {
      if (waves.hasError) return _message('تعذّر تحميل الموجات المملوكة.');
      final ids = waves.data;
      if (ids == null) return const Center(child: CircularProgressIndicator());
      return StreamBuilder<int?>(
        stream: _equipped,
        builder: (context, selection) {
          if (selection.hasError) return _message('تعذّر التحقق من الموجة المستخدمة.');
          if (selection.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          return GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 140,
              mainAxisExtent: 132,
              mainAxisSpacing: 5,
              crossAxisSpacing: 5,
            ),
            itemCount: ids.length + 1,
            itemBuilder: (context, index) => _waveTile(
              index == 0 ? 0 : ids[index - 1],
              selection.data,
            ),
          );
        },
      );
    },
  );

  Widget _message(String text) => Center(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: _muted)),
    ),
  );

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: _surface,
          foregroundColor: _ink,
          title: const Text('زيناتي'),
          centerTitle: true,
          actions: [
            IconButton(
              tooltip: 'إطارات VIP',
              icon: const Icon(Icons.workspace_premium_outlined),
              onPressed: () => Navigator.of(context).push<void>(ThemedPageRoute(page: 'VipDecorationsScreen',
                builder: (_) => VipDecorationsScreen(uid: widget.uid),
              )),
            ),
            IconButton(
              tooltip: 'المركز التجاري',
              icon: const Icon(Icons.shopping_bag_outlined),
              onPressed: _openStore,
            ),
          ],
          bottom: const TabBar(
            labelColor: _accent,
            unselectedLabelColor: _muted,
            indicatorColor: _accent,
            tabs: [
              Tab(text: 'موجات الصوت'),
              Tab(text: 'الخلفيات'),
              Tab(text: 'آيدي مميز'),
            ],
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (_busy) const LinearProgressIndicator(color: _accent),
              Expanded(child: TabBarView(
                children: [
                  _ownedWaves(),
                  _message('ما عندك خلفيات مشتراة.'),
                  StreamBuilder<PremiumIdAlias?>(
                    stream: _alias,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) return _message('تعذّر تحميل الآيدي المميز.');
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final alias = snapshot.data;
                      return alias == null
                          ? _message('ما عندك آيدي مميز حاليًا.')
                          : Center(child: PremiumIdBadge(alias: alias));
                    },
                  ),
                ],
              )),
            ],
          ),
        ),
      ),
    ),
  );
}
