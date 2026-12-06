// ignore_for_file: deprecated_member_use
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../services/room_service.dart';
import '../services/agora_voice_service.dart';
import '../services/member_presence_service.dart';
import '../widgets/styled_room_card.dart';
import '../widgets/home_campaign_banner.dart';
import '../widgets/burgundy_theme.dart';
import '../widgets/room_thumbnail.dart';
import 'room_screen.dart';
import 'room_tracking_notices_screen.dart';
import 'profile_screen.dart';
import 'messages_screen.dart';
import 'popular_rooms.dart';
import 'features_screen.dart';
import 'game_screen.dart';
import 'castle_overview_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _browseNavigator = GlobalKey<NavigatorState>();
  ({String name, int? seats, String? id})? _activeRoom;
  bool _roomExpanded = false;
  AgoraVoiceService? _activeRoomVoice;
  final _miniRoomOffset = ValueNotifier<Offset?>(null);
  ({String? name, Blob? image, String? url})? _activeRoomCard;
  final _roomStyle = ValueNotifier(RoomStyle.burgundy);
  int selectedTab = 1;
  int _lastStandardTab = 1;
  static const _castleTab = 5;
  int selectedCategory = 0;
  final List<String> myMoments = [];

  static const _navigationHeight = 58.0;

  static const Color gold = Color(0xFFFFC86B);
  static const Color purple = Color(0xFF27D7D0);

  final List<Map<String, dynamic>> rooms = [
    {
      'title': 'سوالف آخر الليل',
      'subtitle': 'ضحك • تعارف • أصدقاء',
      'listeners': 128,
      'color': Color(0xFF287E91),
      'category': 0,
    },
    {
      'title': 'مجلس 3ynksa',
      'subtitle': 'أهلاً بالجميع في مجلسنا',
      'listeners': 76,
      'color': Color(0xFF267C78),
      'category': 1,
    },
    {
      'title': 'موسيقى وهدوء',
      'subtitle': 'مساحة للاسترخاء والدردشة',
      'listeners': 42,
      'color': Color(0xFF66558D),
      'category': 2,
    },
    {
      'title': 'تحدي الأسئلة',
      'subtitle': 'شاركنا التحدي واربح قلوباً',
      'listeners': 91,
      'color': Color(0xFF987044),
      'category': 1,
    },
  ];

  MemberPresenceService? _presence;

  @override
  void initState() {
    super.initState();
    final uid = Firebase.apps.isEmpty ? null : FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) _presence = MemberPresenceService(uid);
  }

  @override
  void dispose() {
    _miniRoomOffset.dispose();
    _roomStyle.dispose();
    _presence?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final room = _activeRoom;
    return PopScope<void>(
      canPop: !_roomExpanded,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _roomExpanded) _minimizeRoom();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          NavigatorPopHandler<void>(
            enabled: !_roomExpanded,
            onPopWithResult: (_) => _browseNavigator.currentState?.maybePop(),
            child: Navigator(
              key: _browseNavigator,
              pages: [
                MaterialPage<void>(
                  key: const ValueKey('home'),
                  child: Builder(builder: _buildHome),
                ),
              ],
              onDidRemovePage: (_) {},
            ),
          ),
          if (room != null)
            Offstage(
              offstage: !_roomExpanded,
              child: ExcludeFocus(
                excluding: !_roomExpanded,
                child: TickerMode(
                  enabled: _roomExpanded,
                  child: RoomScreen(
                    voiceService: _activeRoomVoice,
                    onJoinTrackedRoom: _joinTrackedRoom,
                    roomName: room.name,
                    initialSeatCount: room.seats,
                    roomId: room.id,
                    onMinimize: _minimizeRoom,
                    onExit: _closeRoom,
                    onBrowse: _browseFromRoom,
                    onMessages: () {
                      _minimizeRoom();
                      _browseNavigator.currentState?.popUntil((route) => route.isFirst);
                      setState(() => selectedTab = 2);
                    },
                    onCardChanged: _updateActiveRoomCard,
                  ),
                ),
              ),
            ),
          if (room != null && !_roomExpanded) _minimizedRoom(room.name),
        ],
      ),
    );
  }

  Widget _buildHome(BuildContext context) {
    final isAccount = selectedTab == 3;
    final burgundy = selectedTab == 1 || selectedTab == 4;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: selectedTab == _castleTab || isAccount ? null : AppBar(
          backgroundColor: burgundy ? BurgundyTheme.background : const Color(0xFF111D2B),
          foregroundColor: burgundy ? BurgundyTheme.ink : Colors.white,
          toolbarHeight: 48,
          titleSpacing: 12,
          title: Row(
            children: [
              Container(
                width: 35,
                height: 35,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: burgundy ? const [BurgundyTheme.line, BurgundyTheme.panel] : const [purple, Color(0xFF087B91)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.graphic_eq_rounded, color: Colors.white),
              ),
              const SizedBox(width: 10),
              const Text(
                'Roqksa',
                style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .5),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'البحث',
              onPressed: () => _showSearch(context),
              icon: const Icon(Icons.search_rounded),
            ),
            _notificationsButton(),
            const SizedBox(width: 5),
          ],
        ),
        extendBody: true,
        backgroundColor: isAccount ? ProfileScreen.background : burgundy ? BurgundyTheme.background : const Color(0xFF0B1320),
        body: Container(
          decoration: const BoxDecoration(gradient: LinearGradient(
            begin: Alignment.topRight, end: Alignment.bottomLeft,
            colors: [Color(0xFF172C3D), Color(0xFF0B1320), Color(0xFF111B2A)],
          )),
          child: SafeArea(top: false, child: _buildSelectedPage()),
        ),
        floatingActionButtonLocation: burgundy ? FloatingActionButtonLocation.endFloat : FloatingActionButtonLocation.centerFloat,
        floatingActionButton: isAccount || MediaQuery.viewInsetsOf(context).bottom > 0
            ? null
            : FloatingActionButton(
                heroTag: null,
                tooltip: 'القلعة',
                backgroundColor: const Color(0xFF203E51),
                shape: CircleBorder(
                  side: BorderSide(
                    color: selectedTab == _castleTab ? gold : const Color(0xFFC3CFFF),
                    width: 2.5,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                onPressed: () {
                  if (selectedTab == _castleTab) return;
                  setState(() {
                    _lastStandardTab = selectedTab;
                    selectedTab = _castleTab;
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Image.asset(
                    'assets/tribes/world-castle-1.webp',
                    fit: BoxFit.contain,
                  ),
                ),
              ),
        bottomNavigationBar: ClipRect(child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: NavigationBar(
          backgroundColor: isAccount || burgundy ? const Color(0xF235111A) : const Color(0xE6141D2B),
          height: _navigationHeight,
          labelTextStyle: WidgetStatePropertyAll(TextStyle(fontSize: 10)),
          indicatorColor: isAccount || burgundy ? const Color(0xFF713940) : const Color(0xFF24565C),
          selectedIndex: selectedTab == _castleTab ? _lastStandardTab : selectedTab,
          onDestinationSelected: (value) => setState(() => selectedTab = value),
          destinations: [
            const NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore, color: purple), label: 'استكشاف'),
            NavigationDestination(icon: const Icon(Icons.mic_none_rounded), selectedIcon: Icon(Icons.mic_rounded, color: burgundy ? gold : purple), label: 'الغرف'),
            const NavigationDestination(icon: Icon(Icons.chat_bubble_outline_rounded), selectedIcon: Icon(Icons.chat_bubble_rounded, color: purple), label: 'الرسائل'),
            NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded, color: isAccount ? ProfileScreen.accent : purple), label: 'حسابي'),
            NavigationDestination(icon: const Icon(Icons.sports_esports_outlined), selectedIcon: Icon(Icons.sports_esports, color: burgundy ? gold : purple), label: 'الألعاب والمزيد'),
          ],
        ))),
      ),
    );
  }

  Widget _buildSelectedPage() {
    switch (selectedTab) {
      case 1:
        return _buildRoomsPage();
      case 2:
        return MessagesScreen(onJoinRoom: _joinTrackedRoom, onJoinInvitedRoom: _joinInvitedRoom);
      case 3:
        return ProfileScreen(onJoinRoom: _joinTrackedRoom);
      case 4:
        return const FeaturesScreen();
      case _castleTab:
        return const CastleOverviewScreen();
      default:
        return _buildHomePage();
    }
  }

  Widget _buildHomePage() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(15, 8, 15, 26),
      children: [
        _buildWelcomeBanner(),
        const HomeCampaignBanner(),
        const SizedBox(height: 20),
        _buildSectionTitle('العب مع أصدقائك', 'كل الألعاب', onTap: () {
          setState(() => selectedTab = 4);
        }),
        const SizedBox(height: 10),
        _buildQuickGames(),
        const SizedBox(height: 22),
        _buildSectionTitle('لحظات الأصدقاء', 'عرض الكل'),
        const SizedBox(height: 11),
        _buildMomentsRow(),
        const SizedBox(height: 22),
        _buildSectionTitle('غرف صوتية مقترحة', 'كل الغرف', onTap: () {
          setState(() => selectedTab = 1);
        }),
        const SizedBox(height: 11),
        _buildLiveRooms(),
        const SizedBox(height: 8),
        _buildCreateRoomButton(),
      ],
    );
  }

  Widget _buildQuickGames() {
    const games = <({String name, String subtitle, IconData icon, Color color, int index})>[
      (name: 'كيرم', subtitle: 'تحدي الأصدقاء', icon: Icons.sports_esports_rounded, color: Color(0xFFFFA64D), index: 0),
      (name: 'لودو', subtitle: 'ارمِ النرد', icon: Icons.casino_rounded, color: Color(0xFF57D6A2), index: 1),
      (name: 'جاكارو مجنونة', subtitle: 'حماس وتحدي', icon: Icons.bolt_rounded, color: Color(0xFFFF6E9D), index: 2),
      (name: 'جاكارو عادية', subtitle: 'اللعبة الكلاسيكية', icon: Icons.style_rounded, color: Color(0xFF7EABFF), index: 3),
      (name: 'كاندي', subtitle: 'اجمع الحلوى', icon: Icons.emoji_food_beverage_rounded, color: Color(0xFFB58BFF), index: 4),
      (name: 'من سيربح المليون؟', subtitle: 'اختبر معلوماتك', icon: Icons.emoji_events_rounded, color: Color(0xFFFFD166), index: 5),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: games.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: .92,
        crossAxisSpacing: 9,
        mainAxisSpacing: 9,
      ),
      itemBuilder: (context, index) {
        final game = games[index];
        return Material(
          color: const Color(0xFF172B3B),
          borderRadius: BorderRadius.circular(19),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => GameScreen(gameName: game.name, gameIndex: game.index),
              ),
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(7, 12, 7, 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(19),
                border: Border.all(color: game.color.withValues(alpha: .30)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    game.color.withValues(alpha: .19),
                    const Color(0xFF172B3B),
                  ],
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: game.color.withValues(alpha: .17),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(game.icon, color: game.color, size: 29),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    game.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    game.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 9, color: Colors.white54),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static const _burgundyRoomsBackground = BoxDecoration(
    color: BurgundyTheme.background,
    image: DecorationImage(
      image: AssetImage('assets/profile/burgundy-satin.webp'),
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      opacity: .52,
    ),
  );

  Widget _buildRoomsPage() {
    final user = Firebase.apps.isEmpty ? null : FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const DecoratedBox(
        decoration: _burgundyRoomsBackground,
        child: Center(child: Text('سجّل الدخول لعرض غرفك.')),
      );
    }
    final service = RoomService();
    final joinedRooms = service.watchJoinedRooms(user.uid);
    return ValueListenableBuilder<RoomStyle>(
      valueListenable: _roomStyle,
      builder: (context, style, child) {
        final colors = switch (style) {
          RoomStyle.wave => const [Color(0xFF0C353F), Color(0xFF04121E)],
          RoomStyle.castle => const [Color(0xFF38213E), Color(0xFF120C1E)],
          _ => null,
        };
        return DecoratedBox(
          decoration: style == RoomStyle.burgundy
              ? _burgundyRoomsBackground
              : colors == null
              ? const BoxDecoration()
              : BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: colors,
                  ),
                ),
          child: style == RoomStyle.burgundy
              ? Theme(data: BurgundyTheme.of(context), child: child!)
              : child,
        );
      },
      child: DefaultTabController(
        length: 5,
        child: Column(children: [
          ValueListenableBuilder<RoomStyle>(
            valueListenable: _roomStyle,
            builder: (context, style, _) {
              final accent = style.interfaceAccent;
              final burgundy = style == RoomStyle.burgundy;
              final tabsColor = switch (style) {
                RoomStyle.burgundy => BurgundyTheme.panel,
                RoomStyle.wave => const Color(0xFF0A303A),
                RoomStyle.castle => const Color(0xFF3A2644),
                _ => const Color(0xFF20212B),
              };
              return Column(children: [
                if (burgundy)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(17, 10, 17, 9),
                    child: Column(
                      children: [
                        const Text(
                          'الغرف',
                          style: TextStyle(
                            color: BurgundyTheme.ink,
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: _buildCreateRoomButton(compact: true),
                        ),
                      ],
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'الغرف',
                            style: TextStyle(
                              color: style == RoomStyle.castle ? accent : null,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        _buildCreateRoomButton(compact: true, fill: accent),
                      ],
                    ),
                  ),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: tabsColor,
                    borderRadius: BorderRadius.circular(28),
                    border: burgundy ? Border.all(color: BurgundyTheme.line) : null,
                  ),
                  child: TabBar(
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicator: BoxDecoration(
                      color: burgundy ? BurgundyTheme.field : accent ?? purple,
                      borderRadius: BorderRadius.circular(28),
                      border: burgundy ? Border.all(color: accent!) : null,
                    ),
                    labelColor: burgundy ? BurgundyTheme.ink : Colors.black, unselectedLabelColor: Colors.white70,
                    labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    dividerColor: Colors.transparent,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                    tabs: const [
                      Tab(height: 36, text: 'الشائع'),
                      Tab(height: 36, text: 'أتابع'),
                      Tab(height: 36, text: 'انضممت'),
                      Tab(height: 36, text: 'مؤخرًا'),
                      Tab(height: 36, text: 'غرفتي'),
                    ],
                  ),
                ),
              ]);
            },
          ),
          RoomStylePicker(style: _roomStyle),
          Expanded(child: TabBarView(children: [
            PopularRooms(onOpen: _openRoom, style: _roomStyle),
            _personalRoomList(service.watchFollowedRooms(user.uid), references: true, followed: true),
            _personalRoomList(joinedRooms),
            Column(children: [
              Align(alignment: AlignmentDirectional.centerEnd, child: TextButton(
                onPressed: () async {
                  try { await service.clearRecentRooms(); }
                  catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر مسح السجل.'))); }
                }, child: const Text('مسح السجل'))),
              Expanded(child: _personalRoomList(service.watchRecentRooms(user.uid), references: true)),
            ]),
            _personalRoomList(joinedRooms, ownerUid: user.uid),
          ])),
        ]),
      ),
    );
  }

  Widget _personalRoomList(Stream<QuerySnapshot<Map<String, dynamic>>> stream,
      {bool references = false, bool followed = false, String? ownerUid}) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('تعذر تحميل الغرف.'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final rooms = snapshot.data!.docs;
        final docs = ownerUid == null ? rooms
            : rooms.where((doc) => doc.data()['hostId'] == ownerUid).toList();
        if (docs.isEmpty) return Center(child: Text(ownerUid == null
            ? 'لا توجد غرف في هذه القائمة.'
            : 'ما أنشأت أي غرفة حتى الآن.'));
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 88),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            if (!references) return _personalRoomCard(doc.id, doc.data(), followed, index);
            return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance.collection('rooms').doc(doc.id).snapshots(),
              builder: (context, room) {
                if (room.hasError || (room.hasData && !room.data!.exists)) return const SizedBox.shrink();
                final data = room.data?.data();
                if (data == null) return const SizedBox.shrink();
                return _personalRoomCard(doc.id, data, followed, index);
              });
          });
      });
  }

  Widget _personalRoomCard(String id, Map<String, dynamic> data, bool followed, int index) {
    final title = data['title'] as String? ?? 'غرفة';
    final support = data['supportCount'];
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return Column(children: [
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('rooms').doc(id)
            .collection('participants').snapshots(),
        builder: (context, snapshot) {
          final now = DateTime.now();
          final count = snapshot.data?.docs.where((doc) {
            final seen = doc.data()['lastSeenAt'];
            return seen is Timestamp && now.difference(seen.toDate()).inSeconds <= 100;
          }).length;
          return StyledRoomCard(
            style: _roomStyle,
            palette: index % 3,
            featured: index == 0,
            room: data,
            title: title,
            listeners: snapshot.hasError ? null : count,
            support: support is int ? support : null,
            onOpen: () => _openRoom(title, roomId: id, seatCount: data['seatCount'] as int?),
          );
        }),
      if (uid != null) StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('users').doc(uid)
            .collection('roomFollows').doc(id).snapshots(),
        builder: (context, snapshot) {
          final isFollowing = snapshot.data?.exists ?? followed;
          return Align(alignment: AlignmentDirectional.centerEnd, child: TextButton.icon(
            icon: Icon(isFollowing ? Icons.favorite : Icons.favorite_border),
            label: Text(isFollowing ? 'إلغاء المتابعة' : 'متابعة'),
            onPressed: !snapshot.hasData || snapshot.hasError ? null : () async {
              try { await RoomService().setFollowing(id, !isFollowing); }
              catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر تحديث المتابعة.'))); }
            }));
        }),
    ]);
  }

  Widget _buildWelcomeBanner() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF12AFAE), Color(0xFF087B91), Color(0xFF173C58)],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFF7AF4E9).withValues(alpha: .30)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF16CFC4).withValues(alpha: .20),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            left: -24,
            top: -34,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: .07),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.circle, color: Color(0xFF8BFFC4), size: 8),
                        SizedBox(width: 6),
                        Text('مجتمعك الآن', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.graphic_eq_rounded, color: Color(0xFFFFD27A), size: 32),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'هنا تبدأ\nأجمل السوالف',
                style: TextStyle(fontSize: 29, height: 1.12, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 9),
              const Text(
                'ادخل غرفة صوتية، شارك لحظتك، وتعرّف على أصدقاء جدد',
                style: TextStyle(color: Color(0xD1FFFFFF), height: 1.45, fontSize: 13),
              ),
              const SizedBox(height: 19),
              Row(
                children: [
                  FilledButton(
                    onPressed: () => setState(() => selectedTab = 1),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFFD27A),
                      foregroundColor: const Color(0xFF173C58),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    ),
                    child: const Text('اكتشف الغرف', style: TextStyle(fontWeight: FontWeight.w900)),
                  ),
                  const SizedBox(width: 10),
                  const Text('🎙️  صوت • أصدقاء • متعة', style: TextStyle(fontSize: 11, color: Colors.white70)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, String action, {VoidCallback? onTap}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
        ),
        TextButton(
          onPressed: onTap ?? () => setState(() => selectedTab = 1),
          child: Text(action, style: const TextStyle(color: gold)),
        ),
      ],
    );
  }

  Widget _buildMomentsRow() {
    final items = <({String title, IconData icon, Color color, String? message})>[
      (
        title: myMoments.isEmpty ? 'أضف لحظتك' : 'لحظتك',
        icon: myMoments.isEmpty ? Icons.add_rounded : Icons.person_rounded,
        color: const Color(0xFF168F9B),
        message: myMoments.isEmpty ? null : myMoments.last,
      ),
      (title: 'صديق 1', icon: Icons.person_rounded, color: const Color(0xFFB76E83), message: 'مساء الورد 🌹'),
      (title: 'صديق 2', icon: Icons.person_rounded, color: const Color(0xFF4C8190), message: 'أهلاً بأصدقاء Roqksa'),
      (title: 'صديق 3', icon: Icons.person_rounded, color: const Color(0xFF98713F), message: 'يوم جميل للجميع'),
      (title: 'صديق 4', icon: Icons.person_rounded, color: const Color(0xFF6E8A5C), message: 'نلتقي في الغرف'),
    ];

    return SizedBox(
      height: 91,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 15),
        itemBuilder: (context, index) {
          final item = items[index];
          return SizedBox(
            width: 62,
            child: InkWell(
              onTap: () {
                if (index == 0) {
                  _showMomentComposer();
                } else {
                  _showMoment(item.title, item.message ?? '');
                }
              },
              borderRadius: BorderRadius.circular(14),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: gold, width: 1.7),
                    ),
                    child: CircleAvatar(
                      radius: 25,
                      backgroundColor: item.color,
                      child: Icon(item.icon, color: Colors.white, size: 24),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: Colors.white70),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showMomentComposer() {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('أضف لحظتك'),
        content: TextField(
          controller: controller,
          maxLength: 180,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'ماذا تود أن تشارك أصدقاءك؟',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) {
                setState(() => myMoments.add(value));
              }
              Navigator.pop(dialogContext);
            },
            child: const Text('نشر'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }

  void _showMoment(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  Widget _buildCreateRoomButton({bool compact = false, Color? fill}) {
    return OutlinedButton.icon(
      onPressed: _showCreateRoomInfo,
      icon: const Icon(Icons.add_circle_outline_rounded),
      label: Text(compact ? 'إنشاء غرفة' : 'إنشاء غرفة جديدة'),
      style: OutlinedButton.styleFrom(
        backgroundColor: fill,
        foregroundColor: fill == null ? gold : const Color(0xFF121218),
        side: BorderSide(color: fill ?? gold.withValues(alpha: .5)),
        padding: compact
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
            : const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
    );
  }

  Widget _buildLiveRooms() {
    if (Firebase.apps.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(18),
        child: Center(child: Text('خدمة الغرف المباشرة غير مهيأة حالياً.')),
      );
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Padding(
        padding: EdgeInsets.all(18),
        child: Center(child: Text('سجّل الدخول لعرض الغرف المباشرة.')),
      );
    }

    Widget roomList(Query<Map<String, dynamic>> query, {required String emptyText}) {
      return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Padding(
              padding: EdgeInsets.all(12),
              child: Text('تعذر تحميل الغرف حالياً.', textAlign: TextAlign.center),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(12),
              child: Center(child: Text(emptyText)),
            );
          }
          return Column(
            children: [
              for (final (index, doc) in docs.indexed)
                _personalRoomCard(doc.id, doc.data(), false, index),
            ],
          );
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 18, bottom: 8),
          child: Text('غرف المجتمع', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
        ),
        roomList(
          FirebaseFirestore.instance.collection('rooms')
              .where('visibility', isEqualTo: 'public'),
          emptyText: 'لا توجد غرف عامة منشأة بعد.',
        ),
        const Padding(
          padding: EdgeInsets.only(top: 18, bottom: 8),
          child: Text('غرفي الخاصة والدعوات', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
        ),
        RoomStylePicker(style: _roomStyle),
        roomList(
          FirebaseFirestore.instance.collection('rooms')
              .where('visibility', isEqualTo: 'private')
              .where('memberIds', arrayContains: user.uid),
          emptyText: 'لا توجد غرف خاصة أو دعوات متاحة لك.',
        ),
      ],
    );
  }

  Future<void> _joinInvitedRoom(String roomId) async {
    final user = FirebaseAuth.instance.currentUser;
    final room = await FirebaseFirestore.instance.collection('rooms')
        .doc(roomId).get(const GetOptions(source: Source.server));
    final data = room.data();
    final members = data?['memberIds'];
    if (user == null || data?['active'] != true ||
        (data?['visibility'] != 'public' && (members is! List || !members.contains(user.uid)))) {
      throw StateError('الغرفة غير متاحة الآن.');
    }
    if (!mounted) return;
    _openRoom(data!['title'] as String, roomId: roomId, seatCount: data['seatCount'] as int?);
  }

  Future<void> _joinTrackedRoom(String roomId) async {
    final room = await FirebaseFirestore.instance.collection('rooms')
        .doc(roomId).get(const GetOptions(source: Source.server));
    final data = room.data();
    if (data?['visibility'] != 'public' || data?['active'] != true) {
      throw StateError('الغرفة غير متاحة الآن.');
    }
    if (!mounted) return;
    _openRoom(data!['title'] as String, roomId: roomId, seatCount: data['seatCount'] as int?);
  }

  void _openRoom(String roomName, {int? seatCount, String? roomId}) {
    final current = _activeRoom;
    if (current != null) {
      if (current.id == roomId && (roomId != null || current.name == roomName)) {
        setState(() => _roomExpanded = true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('غادر الروم المفتوح قبل دخول روم آخر.')),
        );
      }
      return;
    }
    if (roomId != null && Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser != null) {
      RoomService().recordRoomVisit(roomId).catchError((Object _) {});
    }
    final voice = AgoraVoiceService();
    if (Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser != null) {
      voice.preparePlayback();
    }
    setState(() {
      _activeRoomVoice = voice;
      _activeRoom = (name: roomName, seats: seatCount, id: roomId);
      _roomExpanded = true;
    });
  }

  void _minimizeRoom() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _roomExpanded = false);
  }

  void _closeRoom() => setState(() {
    _roomExpanded = false;
    _activeRoom = null;
    _activeRoomVoice = null;
    _activeRoomCard = null;
  });

  Future<void> _browseFromRoom(Widget page) async {
    _minimizeRoom();
    await _browseNavigator.currentState?.push<void>(MaterialPageRoute(
      builder: (_) => page,
    ));
  }

  void _updateActiveRoomCard(Map<String, dynamic>? data) {
    final bytes = data?['photoBytes'];
    final next = (
      name: data?['title'] as String?,
      image: bytes is Blob ? bytes : null,
      url: data?['photoUrl'] as String?,
    );
    if (_activeRoomCard != next) setState(() => _activeRoomCard = next);
  }

  Widget _minimizedRoom(String fallbackName) {

    final card = _activeRoomCard;
    final name = card?.name ?? fallbackName;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Positioned.fill(
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, 12, 12,
            math.max(_navigationHeight, keyboard - safeBottom) + 12),
          child: LayoutBuilder(builder: (context, viewport) {
            final size = math.min(90.0, viewport.biggest.shortestSide);
            if (size <= 0) return const SizedBox.shrink();
            final maxX = viewport.maxWidth - size;
            final maxY = viewport.maxHeight - size;
            final initial = Offset(0, math.max(0.0, maxY - 7));
            Offset clamp(Offset position) => Offset(
              position.dx.clamp(0.0, maxX).toDouble(),
              position.dy.clamp(0.0, maxY).toDouble(),
            );

            return ValueListenableBuilder<Offset?>(
              valueListenable: _miniRoomOffset,
              builder: (context, offset, tile) {
                final position = clamp(offset ?? initial);
                return Stack(children: [
                  Positioned(
                    left: position.dx,
                    top: position.dy,
                    width: size,
                    height: size,
                    child: tile!,
                  ),
                ]);
              },
              child: GestureDetector(
                onPanUpdate: (details) {
                  final current = clamp(_miniRoomOffset.value ?? initial);
                  _miniRoomOffset.value = clamp(current + details.delta);
                },
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: Material(
                        elevation: 5,
                        borderRadius: BorderRadius.circular(15),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            RoomThumbnail(
                              bytes: card?.image?.bytes,
                              url: card?.url,
                              size: size,
                              color: const Color(0xFF24565C),
                              radius: 0,
                            ),
                            Align(
                              alignment: Alignment.bottomRight,
                              child: Container(
                                margin: const EdgeInsets.all(6),
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                  color: Color(0xAA0A2428),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.graphic_eq_rounded, color: purple, size: 17),
                              ),
                            ),
                            Tooltip(
                              message: 'فتح الروم: $name',
                              child: InkWell(onTap: () => setState(() => _roomExpanded = true)),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      top: 0,
                      child: Material(
                        color: const Color(0xCB121C25),
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: 'مغادرة الروم',
                          onPressed: _closeRoom,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(width: 32, height: 32),
                          icon: const Icon(Icons.close_rounded, size: 19, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  void _showSearch(BuildContext context) {
    showSearch(
      context: context,
      delegate: _RoomSearchDelegate(
        rooms: rooms,
        onOpen: _openRoom,
      ),
    );
  }

  Widget _notificationsButton() {
    final uid = Firebase.apps.isEmpty ? null : FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return IconButton(
        tooltip: 'الإشعارات',
        onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('سجّل الدخول لعرض إشعاراتك.')),
        ),
        icon: const Icon(Icons.notifications_none_rounded),
      );
    }
    return RoomTrackingRequests(
      key: ValueKey(uid),
      uid: uid,
      builder: (context, requests) => IconButton(
        tooltip: 'الإشعارات',
        icon: Badge(
          isLabelVisible: requests.data?.isNotEmpty ?? false,
          child: const Icon(Icons.notifications_none_rounded),
        ),
        onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (_) => RoomTrackingNoticesScreen(uid: uid),
        )),
      ),
    );
  }

  void _showCreateRoomInfo() {
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();
    var category = 'عام';
    var isPrivate = false;
    var micMode = 'approval';
    var seatCount = 12;
    var saving = false;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إنشاء غرفة جديدة'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      maxLength: 40,
                      decoration: const InputDecoration(
                        labelText: 'اسم الغرفة',
                        hintText: 'مثال: مجلس الأصدقاء',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: descriptionController,
                      maxLength: 160,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'وصف الغرفة'),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: category,
                      decoration: const InputDecoration(labelText: 'التصنيف'),
                      items: const ['عام', 'تعـارف', 'مجالس', 'هدوء', 'ألعاب']
                          .map((value) => DropdownMenuItem(value: value, child: Text(value)))
                          .toList(),
                      onChanged: saving ? null : (value) {
                        if (value != null) setDialogState(() => category = value);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('غرفة خاصة'),
                      subtitle: const Text('تظهر في قائمة غرفك الخاصة فقط حالياً.'),
                      value: isPrivate,
                      onChanged: saving ? null : (value) => setDialogState(() => isPrivate = value),
                    ),
                    DropdownButtonFormField<String>(
                      value: micMode,
                      decoration: const InputDecoration(labelText: 'نظام المايك'),
                      items: const [
                        DropdownMenuItem(value: 'approval', child: Text('طلب مقعد — بموافقة المضيف')),
                        DropdownMenuItem(value: 'open', child: Text('مفتوح للجميع')),
                      ],
                      onChanged: saving ? null : (value) {
                        if (value != null) setDialogState(() => micMode = value);
                      },
                    ),
                    DropdownButtonFormField<int>(
                      value: seatCount,
                      decoration: const InputDecoration(labelText: 'عدد المقاعد'),
                      items: const [8, 10, 12, 14, 16, 20, 24]
                          .map((value) => DropdownMenuItem(value: value, child: Text('$value مقعد')))
                          .toList(),
                      onChanged: saving ? null : (value) {
                        if (value != null) setDialogState(() => seatCount = value);
                      },
                    ),
                    if (isPrivate)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'ملاحظة: الغرفة الخاصة محصورة بمالكها في هذه المرحلة؛ دعوات الأعضاء وكلمة المرور ستضاف بعد تجهيز تحقق آمن.',
                          style: TextStyle(fontSize: 12, color: Colors.orangeAccent),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: saving ? null : () async {
                  setDialogState(() => saving = true);
                  try {
                    final roomId = await RoomService().createRoom(
                      name: nameController.text,
                      description: descriptionController.text,
                      category: category,
                      isPrivate: isPrivate,
                      micMode: micMode,
                      seatCount: seatCount,
                    );
                    if (!dialogContext.mounted) return;
                    Navigator.pop(dialogContext);
                    _openRoom(
                      nameController.text.trim(),
                      seatCount: seatCount,
                      roomId: roomId,
                    );
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم إنشاء الغرفة وحفظ إعداداتها.')),
                      );
                    }
                  } catch (error) {
                    setDialogState(() => saving = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('تعذر إنشاء الغرفة: $error')),
                    );
                  }
                },
                child: saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('إنشاء الغرفة'),
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      nameController.dispose();
      descriptionController.dispose();
    });
  }
}

class _RoomSearchDelegate extends SearchDelegate<void> {
  _RoomSearchDelegate({required this.rooms, required this.onOpen});

  final List<Map<String, dynamic>> rooms;
  final ValueChanged<String> onOpen;

  @override
  String get searchFieldLabel => 'ابحث عن غرفة';

  @override
  List<Widget>? buildActions(BuildContext context) => [
        IconButton(onPressed: () => query = '', icon: const Icon(Icons.clear)),
      ];

  @override
  Widget? buildLeading(BuildContext context) => IconButton(
        onPressed: () => close(context, null),
        icon: const Icon(Icons.arrow_back),
      );

  @override
  Widget buildResults(BuildContext context) => _buildMatches(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildMatches(context);

  Widget _buildMatches(BuildContext buildContext) {
    final matches = rooms.where((room) {
      return (room['title'] as String).contains(query.trim());
    }).toList();

    if (matches.isEmpty) {
      return const Center(child: Text('لا توجد غرف مطابقة'));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: matches.map((room) {
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: room['color'] as Color,
            child: const Icon(Icons.mic, color: Colors.white),
          ),
          title: Text(room['title'] as String),
          subtitle: Text(room['subtitle'] as String),
          trailing: const Icon(Icons.chevron_left),
          onTap: () {
            final name = room['title'] as String;
            close(buildContext, null);
            onOpen(name);
          },
        );
      }).toList(),
    );
  }
}
