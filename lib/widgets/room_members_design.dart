// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/room_moderation_service.dart';
import 'room_member_avatar.dart';

const _cream = Color(0xFFFFE8D2);
const _gold = Color(0xFFFFC574);
const _wine = Color(0xFF360E13);

class RoomMembersSheet extends StatelessWidget {
  const RoomMembersSheet({
    super.key,
    required this.onClose,
    required this.pages,
    this.title = 'في الغرفة',
    this.onRosterSettings,
  });

  final VoidCallback onClose;
  final List<Widget> pages;
  final String title;
  final VoidCallback? onRosterSettings;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: DefaultTabController(
      length: pages.length,
      child: Material(
        color: _wine,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        clipBehavior: Clip.antiAlias,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF42171B), Color(0xFF340B10), Color(0xFF300A0E)],
            ),
            border: Border(top: BorderSide(color: Color(0xFF905258))),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * .91,
              child: Column(
                children: [
                  const SizedBox(height: 9),
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDDBEB1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 64,
                          child: onRosterSettings == null
                              ? null
                              : PopupMenuButton<VoidCallback>(
                                  tooltip: 'خيارات الأعضاء',
                                  icon: const Icon(
                                    Icons.more_horiz,
                                    color: _cream,
                                  ),
                                  onSelected: (action) => action(),
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                      value: onRosterSettings!,
                                      child: const Text('إعدادات الغرفة'),
                                    ),
                                  ],
                                ),
                        ),
                        Expanded(
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: _cream,
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: onClose,
                          style: TextButton.styleFrom(foregroundColor: _gold),
                          child: const Text('تم'),
                        ),
                      ],
                    ),
                  ),
                  if (pages.length > 1)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(14, 1, 14, 10),
                      child: _MemberTabs(),
                    ),
                  Expanded(
                    child: pages.length == 1
                        ? pages.single
                        : TabBarView(children: pages),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _MemberTabs extends StatelessWidget {
  const _MemberTabs();

  @override
  Widget build(BuildContext context) {
    final controller = DefaultTabController.of(context);
    return TabBar(
      dividerColor: Colors.transparent,
      dividerHeight: 0,
      indicatorColor: Colors.transparent,
      indicatorSize: TabBarIndicatorSize.tab,
      labelColor: _cream,
      unselectedLabelColor: _cream,
      labelPadding: const EdgeInsets.symmetric(horizontal: 3),
      labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      unselectedLabelStyle: const TextStyle(fontSize: 13),
      tabs: [
        for (final (index, label) in const [
          'المتواجدون',
          'الزعيم',
          'النجم',
        ].indexed)
          Tab(
            height: 38,
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                final active = controller.index == index;
                return Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border.all(color: _gold, width: active ? 1.2 : .8),
                    borderRadius: BorderRadius.circular(13),
                    gradient: active
                        ? const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFF702026), Color(0xFF530B13)],
                          )
                        : null,
                  ),
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
                );
              },
            ),
          ),
      ],
    );
  }
}

class RoomMemberSearch extends StatelessWidget {
  const RoomMemberSearch({super.key, required this.onChanged});
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TextField(
    onChanged: onChanged,
    cursorColor: _gold,
    style: const TextStyle(color: _cream),
    decoration: InputDecoration(
      isDense: true,
      filled: true,
      fillColor: const Color(0xFF552329),
      prefixIcon: const Icon(
        Icons.search_rounded,
        color: Color(0xFFE5C4BA),
        size: 21,
      ),
      hintText: 'ابحث بالاسم أو المعرّف',
      hintStyle: const TextStyle(color: Color(0xFFE5C4BA), fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(21),
        borderSide: const BorderSide(color: Color(0xFF76383C)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(21),
        borderSide: const BorderSide(color: Color(0xFF76383C)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(21),
        borderSide: const BorderSide(color: _gold),
      ),
    ),
  );
}

class RoomMemberDesignRow extends StatelessWidget {
  const RoomMemberDesignRow({
    super.key,
    required this.name,
    required this.role,
    required this.onOpen,
    this.photo,
    this.status,
    this.options,
  });

  final String name;
  final String? photo;
  final RoomRole role;
  final String? status;
  final VoidCallback onOpen;
  final Widget? options;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: const Color(0xFF90615A),
                  child: RoomMemberAvatar(url: photo, radius: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _cream,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (status case final detail?)
                        Text(
                          detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFDCA9A7),
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(flex: 3, child: _RankBadge(role)),
              ],
            ),
          ),
        ),
      ),
      if (options case final menu?)
        IconTheme(
          data: const IconThemeData(color: _cream),
          child: menu,
        )
      else
        IconButton(
          onPressed: onOpen,
          tooltip: 'فتح ملف العضو',
          color: _cream,
          icon: const Icon(Icons.more_horiz_rounded),
        ),
    ],
  );
}

class _RankBadge extends StatelessWidget {
  const _RankBadge(this.role);
  final RoomRole role;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _RankFrame(),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            switch (role) {
              RoomRole.host => Icons.workspace_premium_rounded,
              RoomRole.superModerator => Icons.shield_rounded,
              RoomRole.moderator => Icons.settings_rounded,
              _ => Icons.person_rounded,
            },
            color: _gold,
            size: 17,
          ),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              role.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _cream, fontSize: 12),
            ),
          ),
        ],
      ),
    ),
  );
}

class _RankFrame extends CustomPainter {
  const _RankFrame();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(10, 1)
      ..lineTo(w - 10, 1)
      ..quadraticBezierTo(w - 5, 1, w - 5, 5)
      ..quadraticBezierTo(w - 1, 5, w - 1, 10)
      ..lineTo(w - 1, h - 10)
      ..quadraticBezierTo(w - 1, h - 5, w - 5, h - 5)
      ..quadraticBezierTo(w - 5, h - 1, w - 10, h - 1)
      ..lineTo(10, h - 1)
      ..quadraticBezierTo(5, h - 1, 5, h - 5)
      ..quadraticBezierTo(1, h - 5, 1, h - 10)
      ..lineTo(1, 10)
      ..quadraticBezierTo(1, 5, 5, 5)
      ..quadraticBezierTo(5, 1, 10, 1)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFF610E18));
    canvas.drawPath(
      path,
      Paint()
        ..color = _gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15,
    );
  }

  @override
  bool shouldRepaint(_RankFrame oldDelegate) => false;
}
