// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/premium_id_store.dart';
import '../services/vip_avatar_frames_service.dart';
import '../services/vip_service.dart';
import '../services/voice_wave_catalog.dart';
import '../widgets/account_card.dart';
import '../widgets/gold_chat_frames.dart';
import '../widgets/profile_appearance_choices.dart';
import '../widgets/premium_id_catalog.dart';
import '../widgets/received_profile_gifts.dart';
import '../widgets/roqksa_palette.dart';
import '../widgets/voice_wave_art.dart';
import '../widgets/room_member_avatar.dart';
import '../widgets/vip_avatar_frame.dart';
import '../widgets/vip_chat_style.dart';
import 'mic_subscription_screen.dart';
import 'voice_wave_details_screen.dart';
import 'vip_screen.dart';

enum _MallCategory {
  frame('إطار الرأس'),
  id('آيدي مميز'),
  entry('دخول مركبات'),
  panel('لوحة'),
  profile('بطاقة البيانات الشخصية'),
  bubbles('فقاعة الدردشة'),
  souvenir('تذكار'),
  wave('موجة الصوت');

  const _MallCategory(this.label);

  final String label;
}

class MallScreen extends StatefulWidget {
  const MallScreen({
    super.key,
    required this.uid,
    required this.memberId,
    this.showVoiceWaves = false,
  });

  final String uid;
  final String memberId;
  final bool showVoiceWaves;

  @override
  State<MallScreen> createState() => _MallScreenState();
}

class _MallScreenState extends State<MallScreen> {
  late final _profile = const VipService().watchProfile(widget.uid);
  late final _frames = const VipAvatarFramesService().watch();
  late final _colors = const VipService().watchColors();
  late final _waveListings = const VoiceWaveCatalog().watch();
  late final _alias = const PremiumIdStore().watchAlias(widget.uid);
  late final _ownerAccess = FirebaseAuth.instance.idTokenChanges().asyncMap(
    (user) async {
      if (user == null || user.uid != widget.uid) return false;
      final claims = await user.getIdTokenResult();
      return FirebaseAuth.instance.currentUser?.uid == user.uid &&
          claims.claims?['roqksaOwner'] == true;
    },
  );

  Future<void> _copyId(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم نسخ الآيدي.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = RoqksaPalette.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: DefaultTabController(
        length: _MallCategory.values.length,
        initialIndex: widget.showVoiceWaves ? _MallCategory.wave.index : 0,
        child: Scaffold(
          backgroundColor: palette.background,
          appBar: AppBar(
            title: const Text('المركز التجاري'),
            actions: [
              Builder(
                builder: (context) => PopupMenuButton<int>(
                  tooltip: 'أقسام المركز التجاري',
                  icon: const Icon(Icons.grid_view_rounded),
                  onSelected: (index) => DefaultTabController.of(context).animateTo(index),
                  itemBuilder: (_) => [
                    for (final category in _MallCategory.values)
                      PopupMenuItem(
                        value: category.index,
                        child: Text(category.label, textDirection: TextDirection.rtl),
                      ),
                  ],
                ),
              ),
            ],
            bottom: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                for (final category in _MallCategory.values)
                  Tab(text: category.label),
              ],
            ),
          ),
          body: StreamBuilder<Map<String, dynamic>?>(
            stream: _profile,
            builder: (context, snapshot) {
              final profile = snapshot.data;
              return TabBarView(
                children: [
                  for (final category in _MallCategory.values)
                    _section(switch (category) {
                      _MallCategory.frame => _framesCatalog(snapshot),
                      _MallCategory.id => _ids(profile),
                      _MallCategory.entry => const Card(
                        child: ListTile(
                          leading: Icon(Icons.directions_car_outlined),
                          title: Text('دخول مركبات'),
                          subtitle: Text('لا توجد دخوليات مركبات متاحة حاليًا.'),
                        ),
                      ),
                      _MallCategory.panel =>
                        ProfileAppearanceChoices(uid: widget.uid),
                      _MallCategory.profile => _profileCard(profile),
                      _MallCategory.bubbles => _bubbles(profile),
                      _MallCategory.souvenir =>
                        ReceivedProfileGifts(uid: widget.uid, gallery: true),
                      _MallCategory.wave => _wave(),
                    }),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _section(Widget child) => SafeArea(
    top: false,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: child,
          ),
        ),
      ],
    ),
  );

  Widget _framesCatalog(AsyncSnapshot<Map<String, dynamic>?> snapshot) {
    if (snapshot.hasError) {
      return const ListTile(title: Text('تعذّر تحميل إطارات VIP.'));
    }
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const LinearProgressIndicator();
    }
    final profile = snapshot.data;
    final chargedLevel = VipService.frameLevelOf(profile);
    if (chargedLevel == 0) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.lock_outline),
          title: Text('إطارات VIP'),
          subtitle: Text('يتاح الإطار عند الحصول على مستوى VIP 1.'),
        ),
      );
    }
    return StreamBuilder<List<int>>(
      stream: _frames,
      builder: (context, snapshot) {
        final frames = snapshot.data ?? VipAvatarFramesService.defaults;
        return Column(
          children: [
            _frame(context, profile, chargedLevel, frames[chargedLevel - 1]),
            const SizedBox(height: 12),
            _catalog([
              for (final (index, frame) in frames.take(chargedLevel).indexed)
                _preview(
                  'VIP ${index + 1}',
                  VipAvatarFramePreview(frame: frame, size: 65),
                ),
            ]),
          ],
        );
      },
    );
  }

  Widget _wave() => StreamBuilder<Map<int, VoiceWaveListing>>(
    stream: _waveListings,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const ListTile(title: Text('تعذّر تحميل موجات الصوت.'));
      }
      final listings = snapshot.data;
      if (listings == null) return const LinearProgressIndicator();
      final visible = VoiceWaveCollection.animatedIds.where(
        (id) => listings[id]?.visible ?? true,
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            VoiceWaveCollection.animatedLabel,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            const ListTile(title: Text('لا توجد موجات معروضة في هذه المجموعة.'))
          else
            _catalog([
              for (final id in visible)
                _preview(
                  VoiceWaveListing.labelFor(id),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: VoiceWaveArt(id: id, size: 62),
                  ),
                  subtitle: (listings[id] ?? const VoiceWaveListing()).priceLabel,
                  onTap: () => Navigator.of(context).push<void>(
                    ThemedPageRoute(page: 'VoiceWaveDetailsScreen',
                      builder: (_) => VoiceWaveDetailsScreen(
                        uid: widget.uid,
                        id: id,
                        listing: (listings[id] ?? const VoiceWaveListing()),
                      ),
                    ),
                  ),
                ),
            ]),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push<void>(
              ThemedPageRoute(page: 'MicSubscriptionScreen',
                builder: (_) => MicSubscriptionScreen(uid: widget.uid),
              ),
            ),
            icon: const Icon(Icons.graphic_eq),
            label: const Text('إدارة شكل المايك'),
          ),
        ],
      );
    },
  );

  Widget _bubbles(Map<String, dynamic>? profile) => StreamBuilder<List<int>>(
    stream: _colors,
    builder: (context, snapshot) {
      final colors = snapshot.data ?? VipService.defaultColors;
      final level = VipService.levelOf(profile);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (level > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text('فقاعتك في الروم · VIP $level'),
            ),
          GoldChatFramePicker(uid: widget.uid),
          _catalog([
            for (var index = 0; index < colors.length; index++)
              _preview(
                'VIP ${index + 1}',
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: VipChatBubble.catalog(
                    level: index + 1,
                    palette: colors,
                    text: 'مرحبًا',
                  ),
                ),
              ),
          ]),
        ],
      );
    },
  );

  Widget _profileCard(Map<String, dynamic>? profile) {
    final name = profile?['displayName'];
    final photo = profile?['photoUrl'];
    final id = profile?['memberId'];
    final memberId = id is String ? id : widget.memberId;
    final bio = profile?['bio'];
    return AccountCard(
      photo: photo is String ? photo : null,
      details: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name is String && name.isNotEmpty ? name : 'حسابي',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (memberId.isNotEmpty)
            Text('ID $memberId', textDirection: TextDirection.ltr),
          if (bio is String && bio.isNotEmpty) Text(bio),
        ],
      ),
    );
  }

  Widget _catalog(List<Widget> items) => GridView(
    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 155,
      mainAxisExtent: 116,
      crossAxisSpacing: 6,
      mainAxisSpacing: 6,
    ),
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    children: items,
  );

  Widget _preview(
    String title,
    Widget preview, {
    String? subtitle,
    VoidCallback? onTap,
  }) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Expanded(child: Center(child: preview)),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
            if (subtitle != null)
              Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    ),
  );

  Widget _frame(
    BuildContext context,
    Map<String, dynamic>? profile,
    int level,
    int frame,
  ) {
    final equipped = VipService.equippedFrameLevelOf(profile) != null;
    final portrait = RoomMemberAvatar(url: profile?['photoUrl'] as String?);
    return SizedBox(
      width: double.infinity,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              VipAvatarFramePreview(frame: frame, size: 112, portrait: portrait),
              const SizedBox(height: 8),
              Text('VIP $level', textDirection: TextDirection.ltr),
              const SizedBox(height: 8),
              Text(equipped ? 'إطارك الحالي' : 'إطار متاح للتركيب'),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'VipDecorationsScreen',
                    builder: (_) => VipDecorationsScreen(uid: widget.uid),
                  ),
                ),
                child: const Text('إدارة الإطار'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ids(Map<String, dynamic>? profile) => StreamBuilder(
    stream: _alias,
    builder: (context, snapshot) {
      final currentId = profile?['memberId'];
      final memberId = currentId is String && currentId.isNotEmpty
          ? currentId
          : widget.memberId;
      final alias = snapshot.data;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _idCard('آيدي الحساب', memberId, empty: 'الآيدي غير متاح حاليًا.'),
          const SizedBox(height: 8),
          if (snapshot.hasError)
            const ListTile(title: Text('تعذّر تحميل الآيدي المميز.'))
          else if (snapshot.connectionState == ConnectionState.waiting)
            const LinearProgressIndicator()
          else if (alias == null)
            _idCard('الآيدي المميز', '', empty: 'ما عندك آيدي مميز حاليًا.')
          else
            Card(
              child: ListTile(
                title: const Text('الآيدي المميز'),
                subtitle: PremiumIdBadge(alias: alias),
              ),
            ),
          const SizedBox(height: 12),
          StreamBuilder<bool>(
            stream: _ownerAccess,
            builder: (context, ownership) => PremiumIdCatalog(
              hasAlias: alias != null,
              owner: !ownership.hasError && ownership.data == true,
              allowOwnerPurchase: true,
            ),
          ),
        ],
      );
    },
  );

  Widget _idCard(String label, String value, {required String empty}) => Card(
    child: ListTile(
      leading: const Icon(Icons.badge_outlined),
      title: Text(label),
      subtitle: Text(
        value.isEmpty ? empty : value,
        textDirection: value.isNotEmpty && RegExp(r'^[a-zA-Z0-9]+$').hasMatch(value)
            ? TextDirection.ltr
            : TextDirection.rtl,
        textAlign: TextAlign.right,
      ),
      trailing: value.isEmpty
          ? null
          : IconButton(
              tooltip: 'نسخ الآيدي',
              icon: const Icon(Icons.copy_outlined),
              onPressed: () => _copyId(value),
            ),
    ),
  );
}
