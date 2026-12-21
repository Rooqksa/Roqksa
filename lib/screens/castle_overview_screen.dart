// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../services/castle_skin_service.dart';
import '../services/tribe_army_service.dart';
import '../services/tribe_city_service.dart';
import '../services/tribe_service.dart';
import '../services/tribe_world_service.dart';
import '../widgets/tribe_castle_theme.dart';
import '../widgets/castle_detail_card.dart';
import '../widgets/tribe_controls.dart';
import 'tribe_city_screen.dart';
import 'tribe_screen.dart';

class CastleOverviewScreen extends StatelessWidget {
  const CastleOverviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = Firebase.apps.isEmpty
        ? null
        : FirebaseAuth.instance.currentUser;
    return user == null
        ? const Center(child: Text('سجّل الدخول لفتح القلعة.'))
        : _CastleOverview(key: ValueKey(user.uid), uid: user.uid);
  }
}

class _CastleOverview extends StatefulWidget {
  const _CastleOverview({super.key, required this.uid});

  final String uid;

  @override
  State<_CastleOverview> createState() => _CastleOverviewState();
}

class _CastleOverviewState extends State<_CastleOverview> {
  late Future<Tribe?> _tribe = const TribeService().forMember(widget.uid);

  void _reload() =>
      setState(() => _tribe = const TribeService().forMember(widget.uid));

  @override
  Widget build(BuildContext context) => FutureBuilder<Tribe?>(
    future: _tribe,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(
          child: OutlinedButton(
            onPressed: _reload,
            child: const Text('إعادة تحميل القلعة'),
          ),
        );
      }
      final tribe = snapshot.data;
      if (tribe == null) {
        return ListView(
          padding: const EdgeInsets.only(bottom: 90),
          children: [
            const _CastleHero(castle: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                style: _enterStyle,
                onPressed: () async {
                  if (await showTribeEditor(context) && mounted) _reload();
                },
                child: const Text('إنشاء قبيلة'),
              ),
            ),
          ],
        );
      }
      return _CastleDashboard(
        key: ValueKey(tribe.id),
        tribe: tribe,
        isLeader: tribe.leaderUid == widget.uid,
        onTribeClosed: _reload,
      );
    },
  );
}

final _enterStyle = FilledButton.styleFrom(
  backgroundColor: const Color(0xFFFFBE44),
  foregroundColor: const Color(0xFF261808),
  minimumSize: const Size.fromHeight(54),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  textStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
);

class _CastleDashboard extends StatefulWidget {
  const _CastleDashboard({
    super.key,
    required this.tribe,
    required this.isLeader,
    required this.onTribeClosed,
  });

  final Tribe tribe;
  final bool isLeader;
  final VoidCallback onTribeClosed;

  @override
  State<_CastleDashboard> createState() => _CastleDashboardState();
}

class _CastleDashboardState extends State<_CastleDashboard> {
  late final _setup = const TribeArmyService().watch(widget.tribe.id);
  late final _city = const TribeCityService().watch(widget.tribe.id);
  late final _second = const TribeCityService(secondary: true)
      .watch(widget.tribe.id);
  late final _marker = const TribeWorldService().castle(widget.tribe.id);

  Future<void> _openTribe() async {
    await Navigator.of(context).push<void>(
      ThemedPageRoute(page: 'TribeScreen',builder: (_) => TribeScreen(id: widget.tribe.id)),
    );
    if (mounted) widget.onTribeClosed();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<TribeArmySetup?>(
    stream: _setup,
    builder: (context, setup) => StreamBuilder<TribeCity?>(
      stream: _city,
      builder: (context, citySnapshot) {
        final castle = setup.data?.castle;
        final design = TribeCastleTheme.forCastle(castle);
        final city = citySnapshot.data;
        final loading = setup.connectionState == ConnectionState.waiting;
        void openCity({bool secondary = false}) {
          Navigator.of(context).push<void>(
            ThemedPageRoute(page: 'TribeCityScreen',
              builder: (_) => TribeCityScreen(
                tribeId: widget.tribe.id,
                isLeader: widget.isLeader,
                castle: castle!,
                tribeName: widget.tribe.name,
                secondary: secondary,
              ),
            ),
          );
        }

        return Theme(
          data: design.pageTheme(Theme.of(context)),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [design.surface, design.background],
              ),
            ),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 90),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: StreamBuilder<WorldCastle?>(
                    stream: _marker,
                    builder: (context, marker) {
                      final equipped = marker.data?.equippedSkin;
                      final artwork = equipped == null
                          ? design.selectionArt
                          : CastleSkin.preview(equipped);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: AspectRatio(
                              aspectRatio: 4 / 3,
                              child: Image.asset(
                                artwork,
                                fit: equipped == null
                                    ? BoxFit.cover
                                    : BoxFit.contain,
                                excludeFromSemantics: true,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          CastleDetailCard(
                            name: widget.tribe.name,
                            artwork: artwork,
                            level: city?.level(CityBuilding.hall),
                            primaryLabel: castle == null
                                ? 'إعداد القلعة'
                                : 'دخول القلعة',
                            onPrimary: loading || setup.hasError
                                ? null
                                : castle == null
                                ? _openTribe
                                : () => openCity(),
                          ),
                          if (castle != null &&
                              city != null &&
                              city.level(CityBuilding.hall) >=
                                  CastleRank.finalLevel)
                            StreamBuilder<TribeCity?>(
                              stream: _second,
                              builder: (context, second) {
                                if (second.hasError) {
                                  return const Padding(
                                    padding: EdgeInsets.only(top: 8),
                                    child: Text('تعذّر تحميل القلعة الثانية.'),
                                  );
                                }
                                if (second.connectionState ==
                                        ConnectionState.waiting ||
                                    (second.data == null && !widget.isLeader)) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: CastleDetailCard(
                                    name: widget.tribe.name,
                                    artwork: design.selectionArt,
                                    level: second.data?.level(
                                      CityBuilding.hall,
                                    ),
                                    secondary: true,
                                    primaryLabel: second.data == null
                                        ? 'بناء القلعة الثانية'
                                        : 'دخول القلعة الثانية',
                                    onPrimary: () => openCity(secondary: true),
                                  ),
                                );
                              },
                            ),
                        ],
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (setup.hasError || citySnapshot.hasError) ...[
                        const SizedBox(height: 14),
                        const Text('تعذر تحميل بعض بيانات القلعة.'),
                      ],
                      const SizedBox(height: 16),
                      if (city != null)
                        _CitySummary(city: city)
                      else if (citySnapshot.connectionState ==
                          ConnectionState.waiting)
                        const LinearProgressIndicator()
                      else if (!citySnapshot.hasError)
                        const Text(
                          'تظهر بيانات الجنود والمؤن بعد تأسيس المدينة.',
                        ),
                      const SizedBox(height: 14),
                      _DashboardCard(
                        child: ListTile(
                          leading: const Icon(
                            Icons.flag_outlined,
                            color: Color(0xFF68E599),
                          ),
                          title: Text(widget.tribe.name),
                          subtitle: Text(
                            'الأعضاء: ${widget.tribe.memberUids.length}',
                          ),
                          trailing: const Icon(Icons.chevron_left),
                          contentPadding: EdgeInsets.zero,
                          onTap: _openTribe,
                        ),
                      ),
                      if (castle != null &&
                          !setup.hasError &&
                          !citySnapshot.hasError &&
                          citySnapshot.connectionState !=
                              ConnectionState.waiting) ...[
                        const SizedBox(height: 18),
                        const Text(
                          'الأهداف',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _DashboardCard(
                          child: Column(
                            children: [
                              _GoalRow(
                                'تأسيس المدينة',
                                city != null,
                                () => openCity(),
                              ),
                              _GoalRow(
                                'ترقية القاعة للمستوى ٢',
                                city != null &&
                                    city.level(CityBuilding.hall) >= 2,
                                () => openCity(),
                              ),
                              _GoalRow(
                                'تدريب أول دفعة من الجنود',
                                city != null && city.totalUnits > 0,
                                () => openCity(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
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

class _CastleHero extends StatelessWidget {
  const _CastleHero({required this.castle});

  final int castle;

  @override
  Widget build(BuildContext context) => TribeCastleBanner(
    design: TribeCastleTheme.forCastle(castle),
    title: 'قلعة القبيلة',
  );
}

class _CitySummary extends StatelessWidget {
  const _CitySummary({required this.city});

  final TribeCity city;

  @override
  Widget build(BuildContext context) {
    final format = MaterialLocalizations.of(context).formatDecimal;
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _DashboardCard(
                title: 'الجنود في المدينة',
                icon: Icons.groups_rounded,
                iconColor: const Color(0xFF64EE91),
                child: Text(format(city.totalUnits), style: _totalStyle),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _DashboardCard(
                title: 'البناء',
                icon: Icons.construction_rounded,
                iconColor: const Color(0xFFFFB064),
                child: Text(
                  'القاعة · ${CastleRank.label(city.level(CityBuilding.hall))}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _DashboardCard(
                title: 'المؤن',
                icon: Icons.inventory_2_outlined,
                iconColor: const Color(0xFFFFB064),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('غذاء ${format(city.stock.food)}'),
                    Text('خشب ${format(city.stock.wood)}'),
                    Text('حجر ${format(city.stock.stone)}'),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _DashboardCard(
                title: 'التدريب المتاح',
                icon: Icons.shield_outlined,
                iconColor: const Color(0xFF7FD7FF),
                child: Text(
                  '${format(city.maxTraining(ArmyUnit.infantry))} مشاة',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow(this.label, this.done, this.onTap);

  final String label;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    trailing: Icon(
      done ? Icons.check_circle_outline : Icons.chevron_left,
      semanticLabel: done ? 'مكتمل' : null,
      color: done ? const Color(0xFF68E599) : null,
    ),
    onTap: done ? null : onTap,
  );
}

const _totalStyle = TextStyle(fontSize: 25, fontWeight: FontWeight.w900);

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    required this.child,
    this.title,
    this.icon,
    this.iconColor,
  });

  final Widget child;
  final String? title;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title case final String label) ...[
          Row(
            children: [
              Icon(icon, color: iconColor, size: 20),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        child,
      ],
    ),
  );
}
